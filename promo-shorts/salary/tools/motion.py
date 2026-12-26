"""حركة كل لقطة (من صورة ثابتة لفيديو). الاسم = أول عمود في motion.txt."""
import json,sys
END=" The camera is nearly still with a very slow push-in. Natural realistic human motion, stable face and identity, documentary film, photorealistic, no text."
S={
't_gran':"The grandmother with round glasses slowly shakes her raised finger while talking, blinks, tilts her head and smiles; her other hand moves gently in the rice."+END,
't_mom':"The woman in the plum hijab walks forward through the doorway carrying the heavy sack of rice, her scarf sways, she blinks and smiles; cars pass softly behind her."+END,
't_gran_hd':"The grandmother with round glasses slowly shakes her raised finger while talking, blinks, tilts her head and smiles; her other hand moves gently in the rice."+END,
't_zado':"The cute round mint-green mascot with a small leaf sprout on its head waves both hands happily, bounces lightly, blinks and laughs. The leaves wobble. Smooth 3D animation, the camera is nearly still.",
'n_open':"The cute round mint-green mascot with a small leaf sprout sways gently and slowly waves one hand, its leaves wobble softly. Very subtle calm motion. The mouth keeps the same small smile and the eyes keep their shape. High quality 3D render, stable, the camera is still, no text.",
'n_happy':"The cute round mint-green mascot with closed happy smiling eyes sways gently from side to side and slowly waves its hands, its leaves wobble softly. Very subtle calm motion. The mouth keeps the same small smile and the eyes keep their shape. High quality 3D render, stable, the camera is still, no text.",
'n_shadow':"The small round mint-green mascot with a leaf sprout on its head turns towards the camera and waves one hand; the big shadow on the wall behind stays still, the warm lamp glows softly. Smooth high quality 3D character animation, stable shape, clean background, the camera is nearly still, no text.",
'e3_night':"The man in the white thobe sits still on the sofa and scrolls on his phone, then slowly raises his head and frowns; phone light flickers on his face, city lights twinkle behind the window."+END,
'e3_coin':"The silver coin stands perfectly still. Golden smoke rises from behind it, curls, twists and drifts slowly upward. Black background, slow motion, the camera is still.",
'e3_face':"The man stares down at the phone, blinks, his eyebrows rise and his eyes widen in disbelief, he slowly shakes his head."+END,
'e3_board':"The man in the white thobe stands before the board, strokes his beard thinking, then slowly raises his hand to point at one card; the red strings sway slightly, dust floats in the lamp light."+END,
'e3_mom':"The woman in the plum hijab looks up thinking, blinks, tilts her head and lifts the paper cup slightly; steam rises, string lights twinkle."+END,
'e3_fahd':"The boy shakes his head to say no, keeps his palm raised, blinks and shrugs with an innocent look; coloured light flickers softly."+END,
'e3_gran':"The grandmother with round glasses looks at the camera, speaks slowly, blinks, gently moves her raised finger and smiles knowingly; the lantern flame flickers."+END,
'e3_hotel':"The man presses the TV remote with his thumb, leans forward and smiles with excitement; bright television light flickers and changes on his face."+END,
'e3_sleep':"The man sleeps, his chest rises and falls slowly, his head tilts a little; blue television light flickers softly over him."+END,
'e3_mirror':"The man slowly points his finger at the mirror, his reflection moves in exactly the same way, his face changes to shock with eyebrows rising."+END,
'e3_coffee':"The man pours a thin stream of golden coffee from the pot, the grandmother laughs and lifts the small cup; steam rises, the lantern flickers."+END,
'e3_next':"The man looks from one envelope to the other, blinks, worries and sighs, his shoulders drop; the lamp light flickers softly."+END,
'e3_family':"The family sits together smiling and looking at the glowing tablet, the father points at it, the children lean in and laugh, the grandmother nods."+END,
'e4_car':"The man in the white thobe smiles proudly, gently tosses and catches the car key in his hand, blinks and glances at the gleaming SUV; warm dusk breeze moves his shemagh gently."+END,
'e4_ac':"The man and woman in the plum hijab smile warmly looking up at the white air conditioner, subtle cool breeze gently sways the curtains; they nod happily."+END,
'e4_alerts':"The man in the parked car stares down at his glowing phone, blinks twice, his eyes widen and eyebrows jump up in sudden shock as red alert light flashes twice on his face, his grip tightens on the steering wheel."+END,
'e4_argue':"The woman in the plum hijab gestures in disbelief, the boy on the sofa slumps his shoulders disappointed, and the father scratches his neck sheepishly and blinks."+END,
'e4_feast':"The father smiles generously and gestures over the warm restaurant table while the family laughs and reaches for tea; golden bokeh lights twinkle softly behind them."+END,
'e4_calm':"The man sleeps peacefully on white pillows, his chest rises and falls slowly, a serene smile rests on his face, warm golden lamp light glows softly."+END,
'e4_next':"The two men's hands hover hesitantly over the folded banknotes on the wooden cafe table, pulling back slightly in awkward hesitation; warm lantern flame flickers."+END,
}
json.dump(S,open(sys.argv[1],'w'),ensure_ascii=False)
