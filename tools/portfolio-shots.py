#!/usr/bin/env python3
"""Portfolio screenshots: copies the test runner's phone renders into prototype/shots as JPEGs.

  1. Render the screens:  Godot --path . res://tests/test_runner.tscn -- --screens   (writes tests/screenshots/)
  2. Run:                 python3 tools/portfolio-shots.py

prototype/ and tools/ carry a .gdignore, so Godot never imports or exports them (the APK stays the same size).
The portfolio copies prototype/ with its tools/sync.mjs (key 'retroarcade').
"""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'tests', 'screenshots')
OUT = os.path.join(ROOT, 'prototype', 'shots')

SHOTS = {  # output name: test-runner screenshot
    'menu': '02_main_menu.png',
    'snake-hub': 'snake_01_hub.png',
    'highway-hub': 'highway_01_hub.png',
    'upgrades': 'highway_02_upgrades.png',
    'how-to-play': '04_how_to_play.png',
    'pause': '13_pause.png',
    'game-over': '14_game_over.png',
    'settings': '09_settings.png',
    'snake': 'snake_02_classic.png',
    'blocks': 'blocks_02_classic.png',
    'bricks-boss': 'bricks_04_boss.png',
    'highway-night': 'highway_05_night.png',
    'balloon': 'balloon_02_play.png',
    'maze-volcano': 'maze_04_volcano.png',
    'tank': 'tank_02_stage1.png',
    'circus': 'circus_02_tightrope.png',
    'bomb': 'bomb_03_level1.png',
    'gold-lava': 'gold_03_lava.png',
}

os.makedirs(OUT, exist_ok=True)
for name, src in SHOTS.items():
    im = Image.open(os.path.join(SRC, src)).convert('RGB')
    im.save(os.path.join(OUT, name + '.jpg'), quality=88, optimize=True, progressive=True)
    print(f'{name}.jpg  {im.width}x{im.height}')
