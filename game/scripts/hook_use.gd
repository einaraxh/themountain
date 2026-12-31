class_name HookUse
extends Handle
## A handle that also answers when his hands are full.


func offer(hands: Hands) -> String:
	return words.call(hands)
