class_name TitleNotes
extends RefCounted
## 日志每条控制在十六个字以内，正好一行。
## 封面上会改来改去的文字都放这里：版本号、邮箱、更新日志。发新版时只改这个文件。

const VERSION := "v0.6.3"
const DATE := "2026.12.26"
const MAIL := "chenshuoyou58@gmail.com" # 留空就不显示邮箱
const GITHUB := "https://github.com/chenshuoyou/please-enter-text" # 项目主页，留空就说还没传
const LETTER: Array[String] = ["这是我的邮箱", "玩的时候遇到问题，可以写信告诉我。", "有什么想法，也欢迎跟我说！"]

const DONE_TITLE := "手机小修版"
const DONE: Array[String] = [
	"手机上大招不再一片红",
	"波普女王的危险区更显眼",
	"招式按住能拖方向放",
	"手机选画选牌更好点",
	"音效只留新版这一套",
]
const NEXT_TITLE := "接下来"
const NEXT: Array[String] = [
	"更多招式和武器",
	"道具和武器图标重做",
	"音乐、音效继续打磨",
	"起一个正式的名字……",
]
