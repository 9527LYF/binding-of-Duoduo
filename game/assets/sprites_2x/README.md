# sprites_2x（2× 渲染密度资产包）

由 `qa/tools/build_2x_assets.mjs` 从 `assets/sprites_hd` 通过 EPX/Scale2x 像素级 2× 提升生成。
物理像素尺寸为 HD 的 2×；`SpriteFactory` 在 `Config.RENDER_DENSITY=2` 时优先加载，逻辑尺寸 = 物理像素 / 2。
共 306 个键。不要手工编辑，重新生成：`node qa/tools/build_2x_assets.mjs`。
