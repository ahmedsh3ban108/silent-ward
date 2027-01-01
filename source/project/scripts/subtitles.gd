extends RefCounted
## Every caption in chapter one, in one table. The words are data, not strings
## buried in the code, so the Arabic pass and any wording change happen here and
## nowhere else. A caption appears only when the sound it names actually plays,
## and only for sounds a player could otherwise miss.

const LINES := {
	"ambient": "[the ward settles]",
	"creak": "[something creaks, far off]",
	"door": "[a door drags open]",
	"monstep": "[footsteps. heavy. not yours.]",
	"paper": "[paper, dry and old]",
	"pickup": "[it comes away in your hand]",
	"click": "[a switch snaps]",
	"fit": "[a cough tears out of you]",
	"wake": "[she wakes]",
	"doc": "[you unfold a page]",
}

static func line(kind: String) -> String:
	return String(LINES.get(kind, ""))
