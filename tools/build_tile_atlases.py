#!/usr/bin/env python3
"""Собирает атласы тайлов из ассет-пака «2D HD Zombie Rural Tileset» и TileSet для Godot.

Запуск из корня проекта:  python3 tools/build_tile_atlases.py
Результат — в art_pack/ (вне git: это производные от лицензионных файлов):
  art_pack/atlases/<категория>.png        — тайлы 128x256, по 4 поворота подряд (N, E, S, W)
  art_pack/atlases/<категория>_big.png    — крупные тайлы 256x512 (деревья, большие объекты)
  art_pack/atlases/index.json             — какой файл пака в какой клетке атласа
  art_pack/rural_tileset.tres             — TileSet: изометрия 128x64, Diamond Down
"""
import glob, json, os, re
from PIL import Image

PACK = "2D HD Zombie Rural Tileset/Isometric Tiles"
OUT = "art_pack/atlases"
TILESET = "art_pack/rural_tileset.tres"
ROTATIONS = ["N", "E", "S", "W"]
OBJECTS_PER_ROW = 4  # 4 объекта x 4 поворота = 16 колонок
# Texture Origin: для 128x256 — 80 (центр верхней грани), для 256x512 — вдвое больше.
ORIGIN = {(128, 256): 80, (256, 512): 160}

def natural(s):
    return [int(t) if t.isdigit() else t for t in re.split(r"(\d+)", s)]

def main():
    os.makedirs(OUT, exist_ok=True)
    groups = {}  # (категория, размер) -> [базовое имя объекта]
    for path in glob.glob(f"{PACK}/*_N.png"):
        base = os.path.basename(path)[:-len("_N.png")]
        cat = re.match(r"[A-Za-z]+", base).group(0)
        size = Image.open(path).size
        if size not in ORIGIN:
            continue  # 546x512 (мельница и т.п.) — пока пропускаем
        groups.setdefault((cat, size), []).append(base)

    index, sources = {}, []
    for (cat, size), bases in sorted(groups.items()):
        bases.sort(key=natural)
        w, h = size
        cols = OBJECTS_PER_ROW * 4
        rows = (len(bases) + OBJECTS_PER_ROW - 1) // OBJECTS_PER_ROW
        atlas = Image.new("RGBA", (cols * w, rows * h), (0, 0, 0, 0))
        name = cat.lower() + ("_big" if size != (128, 256) else "")
        cells = {}
        for i, base in enumerate(bases):
            for r, rot in enumerate(ROTATIONS):
                p = f"{PACK}/{base}_{rot}.png"
                if not os.path.exists(p):
                    continue
                x, y = (i % OBJECTS_PER_ROW) * 4 + r, i // OBJECTS_PER_ROW
                atlas.paste(Image.open(p).convert("RGBA"), (x * w, y * h))
                cells[f"{base}_{rot}"] = [x, y]
        atlas.save(f"{OUT}/{name}.png", optimize=True)
        index[name] = {"tile_size": [w, h], "cells": cells}
        sources.append((name, size, cells))
        print(f"{name:14s} {len(bases):4d} объектов, {len(cells):4d} тайлов, атлас {atlas.size}")

    with open(f"{OUT}/index.json", "w", encoding="utf-8") as f:
        json.dump(index, f, ensure_ascii=False, indent=1)

    # --- TileSet .tres ---
    lines = [f'[gd_resource type="TileSet" format=3]', ""]
    for i, (name, size, cells) in enumerate(sources):
        lines.append(f'[ext_resource type="Texture2D" path="res://{OUT}/{name}.png" id="tex_{i}"]')
    lines.append("")
    for i, (name, size, cells) in enumerate(sources):
        lines += [f'[sub_resource type="TileSetAtlasSource" id="src_{i}"]',
                  f'resource_name = "{name}"',
                  f'texture = ExtResource("tex_{i}")',
                  f'texture_region_size = Vector2i({size[0]}, {size[1]})']
        for (x, y) in sorted(cells.values(), key=lambda c: (c[1], c[0])):
            lines.append(f"{x}:{y}/0 = 0")
            lines.append(f"{x}:{y}/0/texture_origin = Vector2i(0, {ORIGIN[size]})")
        lines.append("")
    lines += ["[resource]", "tile_shape = 1", "tile_layout = 5", "tile_size = Vector2i(128, 64)"]
    for i in range(len(sources)):
        lines.append(f'sources/{i} = SubResource("src_{i}")')
    with open(TILESET, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("TileSet:", TILESET, "источников:", len(sources))

if __name__ == "__main__":
    main()
