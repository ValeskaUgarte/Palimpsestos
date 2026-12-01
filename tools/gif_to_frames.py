#!/usr/bin/env python3
"""Convierte GIFs en secuencias de PNG + un SpriteFrames (.tres) de Godot 4.

Godot no puede cargar GIFs animados. Este script toma cada GIF de una carpeta
(por defecto assets/cinematicas/raw/) y crea:

    assets/cinematicas/<nombre>/frame_000.png, frame_001.png, ...
    assets/cinematicas/<nombre>/<nombre>.tres   (SpriteFrames, animación "default")

El SpriteFrames guarda la velocidad del GIF (cuadros por segundo) y la duración
relativa de cada cuadro, así que se ve igual que el GIF original. Ese .tres se
arrastra a la propiedad "frames" de un plano (CinematicShot) de la cinemática.

Uso (desde la carpeta del proyecto):
    python tools/gif_to_frames.py
    python tools/gif_to_frames.py --max-size 1280        # reduce los GIFs muy grandes
    python tools/gif_to_frames.py --src otra/carpeta --no-loop

Requiere Python 3 y Pillow:  pip install Pillow
"""

import argparse
import re
import sys
import unicodedata
from pathlib import Path

try:
    from PIL import Image, ImageSequence
except ImportError:  # pragma: no cover
    sys.exit("Falta Pillow. Instálalo con:  pip install Pillow")

PROJECT_ROOT = Path(__file__).resolve().parent.parent


def slug(text: str) -> str:
    """Nombre de carpeta seguro: minúsculas, sin acentos ni espacios."""
    text = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode("ascii")
    text = re.sub(r"[^a-zA-Z0-9]+", "_", text).strip("_").lower()
    return text or "cinematica"


def res_path(path: Path) -> str:
    """Ruta res:// de Godot para un archivo dentro del proyecto."""
    relative = path.resolve().relative_to(PROJECT_ROOT)
    return "res://" + relative.as_posix()


def read_frames(gif_path: Path, max_size: int):
    """Devuelve [(imagen RGBA, duración en ms)] y si el GIF se repite."""
    frames = []
    with Image.open(gif_path) as gif:
        loops = "loop" in gif.info
        for frame in ImageSequence.Iterator(gif):
            duration = frame.info.get("duration", gif.info.get("duration", 100)) or 100
            # Muchos GIFs usan 0 o 10 ms para "lo más rápido posible": los navegadores lo tratan como 100 ms.
            if duration < 20:
                duration = 100
            # Pillow ya compone cada cuadro sobre el anterior (cuadros parciales y "disposal" del GIF).
            rgba = frame.convert("RGBA")
            if max_size > 0 and max(rgba.size) > max_size:
                ratio = max_size / float(max(rgba.size))
                new_size = (max(1, round(rgba.width * ratio)), max(1, round(rgba.height * ratio)))
                rgba = rgba.resize(new_size, Image.LANCZOS)
            frames.append((rgba.copy(), int(duration)))
    return frames, loops


def write_sprite_frames(tres_path: Path, png_paths, durations, fps: float, base_ms: float, loop: bool, anim_name: str):
    lines = ['[gd_resource type="SpriteFrames" load_steps=%d format=3]' % (len(png_paths) + 1), ""]
    for index, png in enumerate(png_paths):
        lines.append('[ext_resource type="Texture2D" path="%s" id="%d"]' % (res_path(png), index + 1))
    lines.append("")
    lines.append("[resource]")
    entries = []
    for index, ms in enumerate(durations):
        relative = round(ms / base_ms, 4) if base_ms > 0 else 1.0
        entries.append('{\n"duration": %s,\n"texture": ExtResource("%d")\n}' % (repr(float(relative)), index + 1))
    lines.append("animations = [{")
    lines.append('"frames": [' + ", ".join(entries) + "],")
    lines.append('"loop": %s,' % ("true" if loop else "false"))
    lines.append('"name": &"%s",' % anim_name)
    lines.append('"speed": %s' % repr(round(float(fps), 4)))
    lines.append("}]")
    tres_path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def convert(gif_path: Path, dst_root: Path, max_size: int, force_loop):
    name = slug(gif_path.stem)
    out_dir = dst_root / name
    frames, gif_loops = read_frames(gif_path, max_size)
    if not frames:
        print("  (sin cuadros) " + gif_path.name)
        return
    # Se borran los cuadros anteriores para que no queden sobrantes si el GIF nuevo tiene menos.
    if out_dir.exists():
        for old in out_dir.glob("frame_*.png"):
            old.unlink()
        for old in out_dir.glob("frame_*.png.import"):
            old.unlink()
    out_dir.mkdir(parents=True, exist_ok=True)
    png_paths = []
    durations = []
    for index, (image, ms) in enumerate(frames):
        png = out_dir / ("frame_%03d.png" % index)
        image.save(png, "PNG", optimize=True)
        png_paths.append(png)
        durations.append(ms)
    # Velocidad base = la duración más común; los cuadros más largos llevan duración relativa > 1.
    base_ms = max(set(durations), key=durations.count)
    fps = 1000.0 / base_ms
    loop = gif_loops if force_loop is None else force_loop
    tres = out_dir / (name + ".tres")
    write_sprite_frames(tres, png_paths, durations, fps, base_ms, loop, "default")
    total = sum(durations) / 1000.0
    print("  %s -> %s (%d cuadros, %.2f fps, %.2f s, loop=%s)" % (gif_path.name, res_path(tres), len(png_paths), fps, total, loop))


def main():
    parser = argparse.ArgumentParser(description="Convierte GIFs en PNG + SpriteFrames de Godot.")
    parser.add_argument("--src", default=str(PROJECT_ROOT / "assets" / "cinematicas" / "raw"), help="Carpeta con los GIF (por defecto assets/cinematicas/raw)")
    parser.add_argument("--dst", default=str(PROJECT_ROOT / "assets" / "cinematicas"), help="Carpeta de salida (por defecto assets/cinematicas)")
    parser.add_argument("--max-size", type=int, default=0, help="Lado mayor máximo en píxeles (0 = tamaño original)")
    loop_group = parser.add_mutually_exclusive_group()
    loop_group.add_argument("--loop", dest="loop", action="store_true", default=None, help="Forzar que la animación se repita")
    loop_group.add_argument("--no-loop", dest="loop", action="store_false", help="Forzar que la animación no se repita")
    args = parser.parse_args()

    src = Path(args.src).resolve()
    dst = Path(args.dst).resolve()
    if not src.is_dir():
        sys.exit("No existe la carpeta de GIFs: %s" % src)
    try:
        dst.relative_to(PROJECT_ROOT)
    except ValueError:
        sys.exit("La carpeta de salida debe estar dentro del proyecto (%s)" % PROJECT_ROOT)
    gifs = sorted(p for p in src.iterdir() if p.is_file() and p.suffix.lower() == ".gif")
    if not gifs:
        print("No hay GIFs en %s" % src)
        return
    print("Convirtiendo %d GIF(s) de %s" % (len(gifs), src))
    for gif in gifs:
        try:
            convert(gif, dst, args.max_size, args.loop)
        except Exception as error:  # un GIF roto no detiene los demás
            print("  ERROR con %s: %s" % (gif.name, error))
    print("Listo. Abre Godot para que importe los PNG nuevos.")


if __name__ == "__main__":
    main()
