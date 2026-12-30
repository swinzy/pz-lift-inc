# 僵尸电梯有限公司 | Lift Inc.

<p align="center">
  <a href="README.md">English</a> ·
  <a href="README.uk.md">Українська</a>
</p>

<p align="center">
  <img src="preview.png" alt="Lift Inc." width="240">
</p>

<p align="center">
  <a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3865687849"><img src="https://img.shields.io/badge/Steam_%E5%88%9B%E6%84%8F%E5%B7%A5%E5%9D%8A-%E8%AE%A2%E9%98%85-2a475e?style=for-the-badge" alt="Steam 创意工坊：订阅"></a>
</p>

## 让地图上的电梯真正能用

Project Zomboid 模组（Build 42，基于 42.23.0 制作）。站在地图上任意一部电梯门前，就能乘到其他楼层。支持单人和多人游戏，不依赖其他模组。

## 使用方法
- 面向电梯门，按**互动键**（E）向上选一层，按 **Shift + 互动键**向下选一层。连按可以多选几层；顶层之后回到最低的一层。
- 最后一次按键的一秒后出发。选回当前楼层或走开即可取消。
- 地面层是 1（这里是美国肯塔基），地下室是 B1、B2……。电梯不停的楼层也占编号，所以表盘上可能会跳号。
- 电梯需要电网或发电机供电。

## 沙盒选项
| 选项 | 默认值 |
|---|---|
| 等电梯用时（秒，选好楼层后） | 0.5 |
| 每层用时（秒） | 0.1 |
| 出电梯用时（秒，到达后） | 0.5 |
| 电梯需要电力 | 开 |

## 注意事项
- 每人各乘各的，只带身上的物品。拖着尸体时不能乘电梯。
- 上楼到达时响一声铃，下楼响两声。附近的其他玩家能听到电梯，僵尸听不到。
- 只有开关门的声音，地图上的电梯门不会真的打开。
- 手柄：互动键打开表盘并向上选，方向键上下选，B 取消。也支持分屏。
- 少数电梯在某些楼层的门开在井道另一侧，或者沿墙偏了一格。如果同一层两侧都有门，会从和其他楼层相同的一侧出来。
- 服务器：请让 `AntiCheatNoClip` 保持为 4（关闭，游戏默认值）。开启后它会拒绝乘坐，反复尝试的玩家可能被踢出。其他反作弊选项可以保持开启。
- 请只启用一个电梯模组，否则两个模组会同时响应同一个按键。

## 开发
- `lua tests/run.lua` 运行独立测试。
- 表盘的图片由 `tools/dial.py` 生成，图标由 `tools/icon.py` 生成。
- 仓库里没有任何游戏文件；其他声音直接播放游戏自带的。

## 致谢
铃声来自 organicmanpl 的 [“ding 1.wav”](https://freesound.org/people/organicmanpl/sounds/149270/)，许可证为 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。感谢 organicmanpl 的无私分享！

许可证：[MIT](LICENSE)，图片除外，见 [LICENSE-ARTWORK.md](LICENSE-ARTWORK.md)。

---

- [Steam 创意工坊](https://steamcommunity.com/sharedfiles/filedetails/?id=3865687849)
- 创意工坊 ID：`3865687849`
- 模组 ID：`LiftInc`
