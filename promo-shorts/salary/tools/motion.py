"""حركة كل لقطة (من صورة ثابتة لفيديو). الاسم = أول عمود في motion.txt."""
import json,sys
END=" The camera is nearly still with a very slow push-in. Natural realistic human motion, stable face and identity, documentary film, photorealistic, no text."
S={
't_gran':"The grandmother with round glasses slowly shakes her raised finger while talking, blinks, tilts her head and smiles; her other hand moves gently in the rice."+END,
't_mom':"The woman in the plum hijab walks forward through the doorway carrying the heavy sack of rice, her scarf sways, she blinks and smiles; cars pass softly behind her."+END,
't_gran_hd':"The grandmother with round glasses slowly shakes her raised finger while talking, blinks, tilts her head and smiles; her other hand moves gently in the rice."+END,
't_zado':"The cute round mint-green mascot with a small leaf sprout on its head waves both hands happily, bounces lightly, blinks and laughs. The leaves wobble. Smooth 3D animation, the camera is nearly still.",
}
json.dump(S,open(sys.argv[1],'w'),ensure_ascii=False)
