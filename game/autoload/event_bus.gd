extends Node
## 全局信号总线，供状态切换、房间进出、拾取等事件解耦通信。

signal room_entered(room)
signal room_cleared(room)
signal boss_killed(enemy)
signal boss_phase_changed(enemy)
signal chest_opened(chest)
signal shop_purchased(shop_item)
signal item_picked(id)
signal floor_enter(floor_n)
signal player_hurt(amount)
signal run_win()
signal run_death()
signal rage_full()
signal state_changed(from_state, to_state)
signal toast(name, desc)
