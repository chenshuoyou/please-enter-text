class_name TitleNotes
extends RefCounted
## 日志每条控制在十六个字以内，正好一行。
## 封面上会改来改去的文字都放这里：版本号、邮箱、更新日志。发新版时只改这个文件。

const VERSION := "v0.5"
const DATE := "2026.12.25"
const MAIL := "chenshuoyou58@gmail.com" # 留空就不显示邮箱
const GITHUB := "https://github.com/chenshuoyou/please-enter-text" # 项目主页，留空就说还没传
const LETTER: Array[String] = ["这是我的邮箱", "玩的时候遇到问题，可以写信告诉我。", "有什么想法，也欢迎跟我说！"]

const DONE_TITLE := "第五个试玩版"
const DONE: Array[String] = [
	"新增无尽模式",
	"新增自定义，难度自己调",
	"修好冷却停在 0.1",
	"修好全屏自己缩小",
	"音效换新，打击声分轻重",
]
const NEXT_TITLE := "接下来"
const NEXT: Array[String] = [
	"更多招式和武器",
	"道具和武器图标重做",
	"音乐、音效继续打磨",
	"起一个正式的名字……",
]
