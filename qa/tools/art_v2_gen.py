#!/usr/bin/env python3
"""art_v2 资产一键重建入口。

用法（需要 Python 3 + Pillow + numpy）：
    python qa/tools/art_v2_gen.py [all|env|actors|ui|preview]

输出：game/assets/art_v2/**（PNG + manifest.json）；预览写入 qa/reports/art_v2_preview/。
所有资产均为确定性生成（固定随机种子），重复运行结果一致。
"""
from __future__ import annotations

import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from art_v2 import core  # noqa: E402


def main() -> int:
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    t0 = time.time()
    stats: dict[str, dict] = {}
    if what in ("all", "env"):
        from art_v2 import env_art
        stats["env"] = env_art.generate()
    if what in ("all", "actors"):
        from art_v2 import actors
        stats["actors"] = actors.generate()
    if what in ("all", "ui"):
        from art_v2 import ui_art
        stats["ui"] = ui_art.generate()
    n = core.write_manifest({"generated_by": "qa/tools/art_v2_gen.py", "group": what})
    print(f"[art_v2] generated groups={list(stats)} assets={n} elapsed={time.time() - t0:.1f}s")
    for g, s in stats.items():
        print(f"  {g}: {s}")
    if what in ("all", "preview", "env"):
        try:
            from art_v2 import preview
            preview.build_preview()
            print("[art_v2] preview written to", core.PREVIEW_DIR)
        except Exception as exc:  # 预览失败不影响资产生成
            print("[art_v2] preview skipped:", exc)
    if what in ("all", "preview", "actors"):
        try:
            from art_v2 import actors
            actors.build_preview()
            print("[art_v2] actor previews written to", core.PREVIEW_DIR)
        except Exception as exc:
            print("[art_v2] actor preview skipped:", exc)
    if what in ("all", "preview", "ui"):
        try:
            from art_v2 import ui_art
            ui_art.build_preview()
            print("[art_v2] ui previews written to", core.PREVIEW_DIR)
        except Exception as exc:
            print("[art_v2] ui preview skipped:", exc)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
