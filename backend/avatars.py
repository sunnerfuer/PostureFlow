"""Account-scoped avatar processing and Storage operations (AuthWorker only)."""
import re
from pathlib import Path
from uuid import UUID, uuid4

from PySide6.QtCore import QByteArray, QBuffer, QIODevice, QRectF, QSaveFile, Qt, QUrl
from PySide6.QtGui import QImage, QImageReader, QPainter, QPainterPath

from .database import get_database_path

LIMIT = 5 * 1024 * 1024


class AvatarError(ValueError):
    pass


def owned_path(user_id, value):
    if value and isinstance(value, str) and re.fullmatch(
        re.escape(str(UUID(user_id))) + r"/[0-9a-f]{32}\.png", value
    ):
        return value
    return ""


def cache_file(path):
    return get_database_path().parent / "avatars" / path


def decode(data):
    buf = QBuffer()
    buf.setData(QByteArray(data))
    buf.open(QIODevice.OpenModeFlag.ReadOnly)
    reader = QImageReader(buf)
    reader.setDecideFormatFromContent(True)
    reader.setAutoTransform(True)
    if bytes(reader.format()).lower() not in (b"png", b"jpeg", b"webp"):
        raise AvatarError("Файл повреждён или имеет неподдерживаемый формат.")
    size = reader.size()
    if not size.isValid() or size.width() * size.height() > 32_000_000:
        raise AvatarError("Не удалось прочитать размеры или изображение превышает 32 Мп.")
    image = reader.read()
    if image.isNull():
        raise AvatarError("Не удалось прочитать изображение.")
    side = min(image.width(), image.height())
    square = image.copy((image.width() - side) // 2, (image.height() - side) // 2, side, side)
    return square.scaled(
        512, 512, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)


def prepare(filename):
    file = Path(filename)
    if file.suffix.lower() not in (".png", ".jpg", ".jpeg", ".webp"):
        raise AvatarError("Выберите файл PNG, JPG, JPEG или WEBP.")
    try:
        with file.open("rb") as stream:
            data = stream.read(LIMIT + 1)
    except OSError as exc:
        raise AvatarError("Не удалось открыть выбранный файл.") from exc
    if len(data) > LIMIT:
        raise AvatarError("Размер фотографии превышает 5 МБ.")
    image = decode(data)
    buf = QBuffer()
    buf.open(QIODevice.OpenModeFlag.WriteOnly)
    if not image.save(buf, "PNG"):
        raise AvatarError("Не удалось подготовить фотографию.")
    return bytes(buf.data())


def write_cache(path, data):
    # Transparent corners also work with the Qt Quick software renderer.
    image = decode(data)
    rounded = QImage(512, 512, QImage.Format.Format_ARGB32_Premultiplied)
    rounded.fill(Qt.GlobalColor.transparent)
    with QPainter(rounded) as painter:
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        clip = QPainterPath()
        clip.addEllipse(QRectF(0, 0, 512, 512))
        painter.setClipPath(clip)
        painter.drawImage(0, 0, image)
    file = cache_file(path)
    file.parent.mkdir(parents=True, exist_ok=True)
    output = QSaveFile(str(file))
    if not output.open(QIODevice.OpenModeFlag.WriteOnly) or not rounded.save(output, "PNG") or not output.commit():
        raise AvatarError("Не удалось записать локальную копию фотографии.")
    return QUrl.fromLocalFile(str(file)).toString()


def cached_url(path):
    if path:
        file = cache_file(path)
        if file.is_file() and not QImage(str(file)).isNull():
            return QUrl.fromLocalFile(str(file)).toString()
    return ""


def change(client, user, data, publish):
    uid = str(UUID(str(user.id)))
    old = owned_path(uid, (user.user_metadata or {}).get("avatar_path"))
    bucket = client.storage.from_("avatars")
    new = ""
    if data is not None:
        new = f"{uid}/{uuid4().hex}.png"
        bucket.upload(new, data, {"content-type": "image/png"})
    # A timeout can occur after Auth has committed. Never delete either object
    # on an ambiguous response; the next verified profile resolves the pointer.
    updated = client.auth.update_user({"data": {"avatar_path": new or None}}).user
    if not updated or str(updated.id) != uid or ((updated.user_metadata or {}).get("avatar_path") or "") != new:
        raise AvatarError("Сервер не подтвердил изменение. Проверьте фото при повторном входе.")
    warning = ""
    url = ""
    if new:
        try:
            url = write_cache(new, data)
        except (OSError, AvatarError):
            warning = "Фото сохранено в облаке. Локальная копия временно недоступна."
    publish(uid, new, url)
    if old:
        try:
            cache_file(old).unlink(missing_ok=True)
            if not bucket.remove([old]):
                raise AvatarError("Удаление не подтверждено.")
        except Exception:
            warning += " Не удалось подтвердить очистку прежней копии фотографии."
    return warning.strip()
