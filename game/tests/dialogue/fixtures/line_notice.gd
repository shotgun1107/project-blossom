extends RefCounted

const PROGRAM := {
	"entry": "다리",
	"characters": {},
	"assets": {},
	"variables": {},
	"clues": {"회색비둘기첫익사": {"타입": "논리", "기본값": false}},
	"scenes":
	{
		"다리":
		[
			{"op": "복귀점", "값": "회색비둘기1514"},
			{"op": "대사", "인물": null, "글": "시각"},
			{"op": "대사", "인물": null, "글": "익사"},
			{"op": "단서획득", "값": "회색비둘기첫익사"},
			{"op": "강제회귀", "값": {"구간": "회색비둘기1514", "과거": false}},
		],
	},
}


static func matches(notice: Control, destination := "복귀점   ·   15:14") -> bool:
	return (
		notice.visible
		and notice.get_node("Details/Destination").text == destination
		and notice.get_node("Details/Memory").text == "남은 기억   ·   첫 익사"
	)
