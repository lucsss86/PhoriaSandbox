extends RefCounted
## Offline language bank. Composable, authored responses, never arbitrary code.
const PROMPTS={
	"Greetings":["Hey, how's it going?","Hello there!","Morning!","What's up?","Nice to meet you.","How are you doing?","Hey, buddy!","Got a minute?"],
	"Questions":["What's your name?","How are you feeling?","What are you doing?","Where are you going?","What do you think of me?","Did you see what happened?","Are you scared?","Why?","Do you remember me?","What did I just say?"],
	"Friendly":["You're pretty cool.","I like you.","Nice work!","Thanks for helping.","You're doing great.","We can be friends.","I'm here for you.","Don't worry, you're safe."],
	"Teasing":["Nice moves, grandpa.","Is that your best?","You're such a goof.","You're looking a little lost.","Hey, sleepyhead!","That was awkward.","Nice one, genius.","You look ridiculous."],
	"Insults":["You're an idiot.","Shut up.","You're annoying.","What is wrong with you?","Get lost, loser.","Nobody asked you.","You're pathetic.","You're a jerk."],
	"Threats":["Back off.","Don't come any closer.","You want trouble?","Leave me alone or else.","I'm warning you.","Stop right there.","I'll hurt you.","Get away from me."],
	"Apologies":["I'm sorry.","I didn't mean it.","My bad, dude.","Let's start over.","I shouldn't have done that.","Please forgive me.","I was just joking.","No hard feelings?"],
	"Requests":["Follow me.","Stay here.","Go away.","Wave at me.","Can you help me?","Pick up that block.","Push that object.","Kick that block.","Take a break.","Look at me."],
	"Conversation":["Tell me something about yourself.","What's happening around here?","Do you like this place?","What do you want to do?","I had a strange day.","Have you made any friends?","That's interesting.","Tell me more."],
	"Feelings":["Are you hurt?","How are you holding up?","I am here for you.","It is okay to be upset.","Do you need someone to stay with you?","Are you feeling better?"],
	"Events":["What happened?","Did you see who did it?","Were you involved?","What did you do?","What happened to your friend?","What is your job?"],
	"Goodbyes":["See you later.","Goodbye.","Take care.","I'll leave you alone.","Have a nice day.","Catch you later."]}
const BANK={
	"pain":["AGH! Oh, God!", "Ow! Ow, ow, ow!", "Ngh—! That hurts!", "Ah! I can't— I can't!", "Oh, damn... I've been hit!", "AAH! Somebody help!", "Gah! Give me a second!", "Ah, crap... it hurts so much!", "Ow! Please, stop!", "N-no... oh, man!", "Ahh! My God!", "Ngh! I'm trying...", "Oof! That really hurt!", "Ah! I need a minute!", "God, that stings!", "Agh! I can't believe this!"],
	"pain_followup":["Ah... it still hurts.", "Ngh... just give me a second.", "I'm trying to keep it together.", "Ow... okay, okay...", "I can't get comfortable.", "Man, this is awful.", "I really need some help here.", "It hurts to move.", "Ah... I'm not doing too good.", "I'm still here. Just... give me a minute.", "I thought it'd stop hurting by now.", "Please, can somebody stay with me?"],
	"sad":["I don't know what to say.", "I keep thinking about them.", "It's just not the same anymore.", "I can't believe they're gone.", "I wish things had gone differently.", "I'm trying, alright?", "I need a moment.", "I don't really feel like talking.", "I miss them already.", "I thought we had more time.", "I... I don't know.", "I'm not okay yet."],
	"comfort_reply":["Thanks. I needed to hear that.", "Would you stay for a minute?", "I appreciate it. Really.", "I'm trying my best.", "I don't know what I'd do without you.", "Okay... I'll try.", "It helps having somebody here.", "Thank you for asking.", "I just need some time.", "Yeah... maybe you're right."],
	"mood_ok":["Pretty good, actually.", "Not too bad. You?", "I've had worse days.", "Just taking things as they come.", "I'm alright, I think.", "Can't complain.", "Oh, you know. Same as usual.", "Feeling pretty good today.", "Better than I was earlier.", "Nothing too exciting going on."],
	"job":["That's what I do around here.", "It's not always exciting.", "I'm just getting on with my day.", "Some days are busier than others.", "That's about it, really.", "I've been doing it for a while.", "I'm figuring things out as I go.", "It keeps me busy."],
	"own_incident":["Yeah. I was involved.", "I know what happened. I was there.", "That was my fight.", "I remember being part of that.", "I wasn't just watching.", "I know. That got out of hand.", "I remember what I did.", "I was the one involved, yeah."],
	"concern":["Hey, are you alright?", "Oh no... can you hear me?", "Easy, I'm here.", "Hey! Look at me for a second.", "Just hang in there, alright?", "Oh, man... someone help!", "Please say something.", "I'm here. You're not alone.", "Are you hurt? Tell me.", "Hey, I'm not going anywhere."],
	"grief":["No... no, not you.", "Come on. Please wake up.", "Why did it have to be you?", "I can't... I can't do this.", "No, please. Please!", "I was just talking to you...", "Don't go. Please don't go.", "I can't believe this is happening.", "Oh, God... no.", "Please, just open your eyes."],
	"comfort":["Hey... I'm here. Come with me.", "They're gone. I'm so sorry.", "You can stop now. You've done enough.", "Please. Let me help you up.", "I know. I know it hurts.", "You don't have to do this alone.", "Come on, take my hand.", "Let's get you somewhere quiet.", "I'm not leaving you here.", "It's okay to let go."],

	"hello":["Hey, what's up?","Oh, hey there.","How's it going?","Hey, man. You alright?","Good to see somebody around here.","Hi! What's on your mind?","Hey, got something to tell me?","Oh, hello!"],
	"friendly":["Aw, thanks!","You're not so bad yourself.","That's nice of you to say.","I appreciate that.","Hey, I needed that today.","Really? Thanks, man.","We get along pretty well.","That actually made me smile."],
	"tease":["Ha! Very funny.","Oh, look who's talking.","Hey, give me a break.","Alright, comedian.","You got jokes, huh?","I'm choosing to ignore that.","Wow. You've been saving that one?","Yeah, yeah. Laugh it up."],
	"insult":["What's your problem?","Hey, that's uncalled for.","You don't have to be a jerk.","Seriously? Grow up.","Could you leave me alone?","I'm not in the mood for this.","Why are you talking to me like that?","Yeah, whatever. Good for you."],
	"threat":["Dude, let's just stop playing around, okay?","Hey, hey. We don't need trouble.","What are you trying to prove?","Can you back up a little?","I'm not looking for a fight.","Easy, man. Take it easy.","Don't do anything stupid.","I don't like where this is going."],
	"panic":["WHAT THE F—! C-calm down, please!","PLEASE! Just leave me alone!","No, no, no! I don't want trouble!","H-holy crap! Get away!","Okay! Okay! I'm backing off!","Stop! Please, stop!","Oh God... oh God...","W-wait! What are you doing?!"],
	"hurt":["OW! What the hell?!","Dude! That hurt!","Hey! What was that for?!","Are you serious right now?!","Agh! Knock it off!","Ow... come on, man.","What is wrong with you?!","That was completely unnecessary!"],
	"fight":["That's enough. Back off!","I'm not just gonna stand here!","Oh, you wanna fight?!","You asked for it!","Try that again and see what happens!","I'm done putting up with you!","Leave me alone, alright?!","I'm defending myself!"],
	"cower":["P-please, don't hit me again!","I'm sorry! Just stop!","I didn't do anything!","No, no... please...","I don't wanna fight you!","Please, just go away!","Okay, okay! I'll leave!","What did I do to you?!"],
	"tank":["Was that supposed to hurt?","Seriously? That's it?","I'm fine. Don't do that again.","You done yet?","Yeah, nice try.","Takes more than that, buddy.","Ow. Anyway...","Can we not do this?"],
	"apology":["Alright. Just don't do it again.","Okay, we're good.","Thanks for saying that.","I appreciate the apology.","I'm still a little shaken up.","Let's just move on.","Fine. I'll give you another chance.","I hope you mean that."],
	"distrust":["I remember what you did.","I'm not sure I trust you yet.","You said that before.","Just keep your distance for now.","Can you blame me for being nervous?","I'm not forgetting that anytime soon.","Maybe. Give me some time.","I don't really want to talk right now."],
	"goodbye":["See you around.","Take care, man.","Later!","Alright, I'm off.","Have a good one.","Catch you later.","Okay. Bye!","See ya."],
	"question":["I'm not really sure, actually.","Good question. I haven't thought about that.","I don't know yet.","Depends on what you mean.","I wish I knew.","What makes you ask?","I'm still figuring that out.","Could you be a little more specific?"],
	"unknown":["Wait, what do you mean?","I didn't quite get that.","Sorry, can you say that another way?","Huh. Tell me a little more.","I'm not following you.","What are you getting at?","Could you explain that?","I don't think I understood."],
	"accept":["Sure, I'll give it a go.","Alright, I can do that.","Okay, give me a second.","Yeah, let's try it.","I'll see what I can do.","Sure thing.","Okay, here goes.","Alright, let's do this."],
	"refuse":["I don't think that's a good idea.","Nah, I'm good.","Sorry, not right now.","I'd rather not.","I don't feel up to that.","Maybe another time.","No thanks.","I can't promise that."],
	"sound":["Whoa! What was that?!","Did you hear that?","That sounded bad.","Holy crap, where'd that come from?","Something's going on over there.","What the hell was that noise?","I don't like that sound.","Hey, did something just happen?"],
	"relief":["Okay... okay. I'm alright.","Man, that was close.","Thank God that's over.","I'm just gonna take a minute.","Alright. Breathe.","I thought that was going to be worse.","Okay, let's get out of here.","I need a minute to calm down."],
	"success":["Hey, that actually worked!","There we go!","Got it!","Not bad, huh?","Okay, I figured it out.","That was easier this time.","Nice! I did it.","See? I can do this."],
	"failure":["Hm, that didn't work.","Oof, heavier than I thought.","I missed it.","Let me try that differently next time.","That was awkward.","Nope. Not quite.","I couldn't get a good grip.","Guess I need more practice."]}
# Each authored intent has its own sentence modifiers. Choose them sparingly,
# rather than mechanically decorating every response.
const MODIFIERS={
	"default":[["","Well, ","Uh... ","Look, ","Honestly, ","I mean, ","Hmm... ","You know, "],[""," You know?"," Just saying."," Anyway."," Alright?"," I guess."," Seriously."," That's all."]],
	"panic":[["","Oh God! ","Wait! ","No, no! ","Dude! ","H-hey! ","Please! ","Agh! "],[""," Please!"," I don't want trouble!"," Just stop!"," Please, leave me alone!"," I can't do this!"," I'm freaking out!"," Okay?!"]],
	"conflict":[["","Look, ","Hey! ","Dude. ","Seriously? ","Come on. ","Listen. ","Man... "],[""," Seriously."," Knock it off."," Give me a break."," You hear me?"," I'm not kidding."," Enough already."," Alright?"]],
	"sound":[["","Wait. ","Hey! ","Whoa... ","Uh-oh. ","Hang on. ","Listen. ","Man... "],[""," Did you hear it too?"," Something isn't right."," Keep an eye out."," I'm not sure what happened."," That was weird."," Be careful."," Stay alert."]],
	"hello":[["","Oh! ","Hey! ","Well, ","Ah! ","Yo! ","Huh. ","Hey there! "],[""," Good to see you."," What's new?"," How's your day?"," Got a minute?"," Everything okay?"," What brings you here?"," Hope you're doing alright."]],
	"goodbye":[["","Well, ","Okay. ","Alright. ","Oh, ","Anyway, ","Right. ","Hmm. "],[""," Take care."," Stay safe."," I'll see you around."," Good luck."," Have a good day."," Don't be a stranger."," Catch you next time."]]
}
static func contains_any(s:String,words:Array)->bool:
	for word in words:
		if s.contains(word):return true
	return false
static func classify(raw:String)->String:
	var s:=raw.to_lower().strip_edges()
	if contains_any(s,["my name is ","call me "]):return "introduce"
	if contains_any(s,["what did i","remember me","remember what","my name","what was my","what do i like","where do i live"]):return "remember"
	if (s.begins_with("i like ") and not s.begins_with("i like you")) or s.begins_with("i live in ") or s.begins_with("remember that "):return "fact"
	if contains_any(s,["what happened","who did it","were you involved","what did you do","what happened to your friend"]):return "incident"
	if contains_any(s,["your job","your occupation","what do you do for a living"]):return "job"
	if contains_any(s,["i am here for you","it is okay to be upset","stay with you","i'm here for you"]):return "comfort"
	if contains_any(s,["are you hurt","holding up","feeling better"]):return "mood"
	if contains_any(s,["your name","who are you","about yourself"]):return "name"
	if contains_any(s,["how are you","how's it going","how are you feeling","are you scared"]):return "mood"
	if contains_any(s,["what are you doing","where are you going","what do you want","what's happening","did you see"]):return "activity"
	if contains_any(s,["think of me","like me","friends"]):return "relationship"
	if contains_any(s,["sorry","my bad","forgive","start over","didn't mean","just joking","hard feelings"]):return "apology"
	if contains_any(s,["goodbye","see you","see ya","take care","catch you","leave you alone","nice day"]):return "goodbye"
	if contains_any(s,["pick up","lift that","lift the"]):return "lift"
	if contains_any(s,["push that","push the"]):return "push"
	if contains_any(s,["kick that","kick the"]):return "kick"
	if contains_any(s,["follow me","come with me"]):return "follow"
	if contains_any(s,["stay here","wait here","take a break"]):return "stay"
	if contains_any(s,["go away","get away","back off","leave me alone","come any closer"]):return "distance"
	if contains_any(s,["wave","look at me"]):return "wave"
	if contains_any(s,["hurt you","kill you","want trouble","warning you","stop right there","or else"]):return "threat"
	if contains_any(s,["idiot","stupid","shut up","loser","pathetic","jerk","annoying","wrong with you","nobody asked"]):return "insult"
	if contains_any(s,["grandpa","goof","sleepyhead","genius","ridiculous","your best","awkward","little lost"]):return "tease"
	if contains_any(s,["thanks","thank you","cool","nice work","great","i like you","safe","here for you","help me"]):return "friendly"
	if s.begins_with("why") or contains_any(s,["tell me more","that's interesting","what do you mean"]):return "followup"
	if s.begins_with("hey") or s.begins_with("hi ") or s in ["hi","hi!","hi."] or s.begins_with("hello") or s.begins_with("morning") or s.begins_with("what's up"):return "hello"
	if s.ends_with("?") or s.begins_with("what ") or s.begins_with("how "):return "question"
	return "unknown"
static func modifiers(intent:String)->Array:
	if intent in ["panic","cower"]:return MODIFIERS.panic
	if intent in ["hurt","fight","tank","insult","threat","distrust"]:return MODIFIERS.conflict
	if intent=="sound":return MODIFIERS.sound
	if intent=="hello":return MODIFIERS.hello
	if intent=="goodbye":return MODIFIERS.goodbye
	return MODIFIERS.default
static func variant(intent:String,base:int,pre:int,post:int)->String:
	var lines:Array=BANK.get(intent,BANK.unknown);var m:Array=modifiers(intent)
	var line:String=lines[posmod(base,lines.size())];var prefix:String=m[0][posmod(pre,8)];var suffix:String=m[1][posmod(post,8)]
	if prefix.ends_with(", ") and not line.begins_with("I") and not line.begins_with("WHAT") and not line.begins_with("NO") and not line.begins_with("PLEASE"):
		line=line.left(1).to_lower()+line.substr(1)
	return prefix+line+suffix
static func variant_count()->int:
	var unique:Dictionary={}
	for intent in BANK:
		if intent in ["pain","pain_followup","sad","comfort_reply","mood_ok","job","own_incident","concern","grief","comfort"]:
			for line in BANK[intent]:unique[line]=true
			continue
		for base in range(BANK[intent].size()):
			for pre in range(8):
				for post in range(8):unique[variant(intent,base,pre,post)]=true
	return unique.size()
static func say(intent:String,rng:RandomNumberGenerator,last:String="",intense:bool=false)->String:
	var lines:Array=BANK.get(intent,BANK.unknown);var base:int=rng.randi_range(0,lines.size()-1)
	if intent in ["pain","pain_followup","sad","comfort_reply","mood_ok","job","own_incident","concern","grief","comfort"]:
		return str(lines[(base+1)%lines.size()]) if str(lines[base])==last else str(lines[base])
	var pre:int=rng.randi_range(1,7) if rng.randf()<(0.35 if intense else 0.22) else 0
	var post:int=rng.randi_range(1,7) if rng.randf()<(0.28 if intense else 0.16) else 0
	var line:String=variant(intent,base,pre,post)
	if line==last:line=variant(intent,base+1,pre,post)
	return line
