"""Upload finalized sessions for one verified Supabase user."""
from contextlib import closing
from datetime import datetime, timezone
from uuid import UUID

from .database import get_connection
from .sync_repository import pending_sessions, pending_deletions, confirm_deletion


def claim_upload(session_id, user_id):
    # Commit the marker before any HTTP request. If the session is deleted
    # after this point, SQLite queues a cloud deletion for the next worker cycle.
    stamp = datetime.now(timezone.utc).isoformat(timespec='seconds')
    with closing(get_connection()) as connection, connection:
        result = connection.execute(
            """UPDATE monitoring_sessions
               SET sync_started_at = COALESCE(sync_started_at, ?)
               WHERE id = ? AND user_id = ? AND synced_at IS NULL
                 AND status IN ('completed', 'interrupted')""",
            (stamp, session_id, user_id),
        )
        return result.rowcount == 1


def mark_synced(session_id, user_id):
    stamp = datetime.now(timezone.utc).isoformat(timespec='seconds')
    with closing(get_connection()) as connection, connection:
        result = connection.execute(
            """UPDATE monitoring_sessions SET synced_at = ?
               WHERE id = ? AND user_id = ? AND synced_at IS NULL
                 AND status IN ('completed', 'interrupted')""",
            (stamp, session_id, user_id),
        )
        if result.rowcount != 1:
            raise RuntimeError('Local session changed during upload')


def _upsert_confirmed(client, table, rows):
    if not rows:
        return
    result = client.table(table).upsert(
        rows, on_conflict='id', returning='representation'
    ).execute()
    expected = {str(UUID(row['id'])) for row in rows}
    actual = {str(UUID(row['id'])) for row in result.data}
    if actual != expected:
        raise RuntimeError('Server did not confirm every record')


def delete_pending(client, user_id, report=print, limit=None):
    """Retry durable deletions for this owner; absent rows are already deleted."""
    owner = str(UUID(user_id))
    queue = pending_deletions(owner, limit=limit)
    removed = failed = 0
    if queue:
        report(f'Сеансов к удалению из облака: {len(queue)}')
    for session_id in queue:
        try:
            session_id = str(UUID(session_id))
            client.table('monitoring_sessions').delete().eq(
                'id', session_id
            ).eq('user_id', owner).execute()
            # A previous successful request may have lost its response.
            # Check absence rather than requiring a returned deleted row.
            remaining = client.table('monitoring_sessions').select('id').eq(
                'id', session_id
            ).eq('user_id', owner).execute()
            if remaining.data != []:
                raise RuntimeError('Cloud session still present')
            confirm_deletion(session_id, owner)
            removed += 1
            report(f'  Удалено из облака: {session_id}')
        except Exception as exc:
            failed += 1
            report(f'  Ошибка удаления: {session_id} | {type(exc).__name__}')
    return removed, failed


def upload_pending(client, user_id, report=print, limit=None):
    """Use an already verified, authenticated client."""
    owner = str(UUID(user_id))
    removed, delete_failed = delete_pending(client, owner, report, limit)
    if removed or delete_failed:
        report(f'Удалено из облака: {removed}, ошибок удаления: {delete_failed}')
    queue = pending_sessions(owner, limit=limit)
    report(f'Сеансов к отправке: {len(queue)}')
    sent = 0
    failed = 0
    for entry in queue:
        session = entry['session']
        session_id = session['id']
        stage = 'сеанс'
        try:
            if session['user_id'] != owner:
                raise ValueError('Owner mismatch')
            if not claim_upload(session_id, owner):
                # Locally deleted or already synced since queue was read.
                continue
            _upsert_confirmed(client, 'monitoring_sessions', [session])
            stage = 'паузы'
            _upsert_confirmed(client, 'session_pauses', entry['pauses'])
            stage = 'отметка SQLite'
            mark_synced(session_id, owner)
            sent += 1
            report(f'  OK: {session_id} | пауз: {len(entry["pauses"])}')
        except Exception as exc:
            failed += 1
            # Never print raw HTTP errors, headers or tokens.
            report(f'  Ошибка: {session_id} | этап: {stage} | {type(exc).__name__}')
    return sent, failed + delete_failed
