class_name SfxBank
extends Resource
## 算好的合成音效存档：音效是启动时用代码算出来的，每次都算要九秒，算一次存在这里，之后直接读。

@export var stamp: int = 0 # 算它的那份 sfx.gd 的指纹，代码改了就重算
@export var data: Dictionary = {} # 名字 -> [PackedByteArray…]（16 位单声道）
