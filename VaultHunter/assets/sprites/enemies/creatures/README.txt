Optional per-creature art. Name the file after the creature, lowercase, with underscores:
  the_rootmother.png, burrow_gnawer.png, lord_tinsel_of_the_midden.png, grey_wolf.png ...
It replaces the generic body (blob/beast/humanoid/...) for that creature and is drawn WITHOUT tint.
Paint it at the generic scale: a radius-16 creature fills roughly a 32x32 area of a 96x96 frame,
anchored at (48,60). Bigger creatures are scaled up automatically. Strips of 4 frames animate at 6 fps
(add an entry to ../../sprites.json to change frame size, anchor or fps).
