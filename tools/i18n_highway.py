#!/usr/bin/env python3
"""Retro Highway translations: the source table for i18n/<lang>.po.

MACHINE-WRITTEN. Every translation below was written by an AI model, not by a
native speaker, and needs native review before release (see README).

Keys are the exact English UI text (msgid). Format markers (%d, %s, %ds, %.1f)
must appear in the same order in each translation; tests/extra/highway_languages.gd
checks that. Vehicle names are product names and stay in English.

The 12 languages added later (Telugu, Kannada, Malayalam, Bengali, Marathi,
Gujarati, Arabic, Japanese, Russian, German, Turkish, Vietnamese) live in
tools/i18n_highway/<code>.json ({English: translation}), also MACHINE-WRITTEN.
Every English key in T must be in every JSON file (the script refuses otherwise).

Run:  python3 tools/i18n_highway.py   (rewrites i18n/*.po)
"""
import json
import os
import re

LANGS = ["ta", "hi", "es", "pt_BR", "id", "fr"]
EXTRA = ["te", "kn", "ml", "bn", "mr", "gu", "ar", "ja", "ru", "de", "tr", "vi"]

# (English, Tamil, Hindi, Spanish, Portuguese (Brazil), Indonesian, French)
T = [
    # --- shared shell: hub -------------------------------------------------
    ("Modes", "முறைகள்", "मोड", "Modos", "Modos", "Mode", "Modes"),
    ("More", "மேலும்", "और", "Más", "Mais", "Lainnya", "Plus"),
    ("How to play", "விளையாடுவது எப்படி", "कैसे खेलें", "Cómo jugar", "Como jogar", "Cara bermain", "Comment jouer"),
    ("High scores", "அதிக மதிப்பெண்கள்", "उच्च स्कोर", "Récords", "Recordes", "Skor tertinggi", "Meilleurs scores"),
    ("Skins", "தோற்றங்கள்", "स्किन", "Aspectos", "Visuais", "Skin", "Apparences"),
    ("Achievements", "சாதனைகள்", "उपलब्धियाँ", "Logros", "Conquistas", "Pencapaian", "Succès"),
    ("Upgrades", "மேம்பாடுகள்", "अपग्रेड", "Mejoras", "Melhorias", "Peningkatan", "Améliorations"),
    ("Best", "சிறந்தது", "सर्वश्रेष्ठ", "Mejor", "Melhor", "Terbaik", "Record"),
    ("Stars", "நட்சத்திரங்கள்", "सितारे", "Estrellas", "Estrelas", "Bintang", "Étoiles"),
    ("Awards", "விருதுகள்", "पुरस्कार", "Premios", "Prêmios", "Penghargaan", "Trophées"),
    ("Missions", "பணிகள்", "मिशन", "Misiones", "Missões", "Misi", "Missions"),
    ("PLAY  %s", "விளையாடு  %s", "खेलें  %s", "JUGAR  %s", "JOGAR  %s", "MAIN  %s", "JOUER  %s"),
    ("Play", "விளையாடு", "खेलें", "Jugar", "Jogar", "Main", "Jouer"),
    ("Daily", "தினசரி", "दैनिक", "Diario", "Diário", "Harian", "Quotidien"),
    ("Daily: %s", "தினசரி: %s", "दैनिक: %s", "Diario: %s", "Diário: %s", "Harian: %s", "Quotidien : %s"),
    ("Completed today. Back tomorrow!", "இன்று முடிந்தது. நாளை வாருங்கள்!", "आज पूरा हुआ। कल फिर आइए!", "Completado hoy. ¡Vuelve mañana!", "Concluído hoje. Volte amanhã!", "Selesai hari ini. Kembali besok!", "Terminé pour aujourd'hui. Reviens demain !"),
    ("Score %d  ·  reward %d coins · streak %d", "மதிப்பெண் %d  ·  பரிசு %d நாணயங்கள் · தொடர் %d", "स्कोर %d  ·  इनाम %d सिक्के · लगातार %d", "Puntos %d  ·  premio %d monedas · racha %d", "Pontos %d  ·  prêmio %d moedas · sequência %d", "Skor %d  ·  hadiah %d koin · beruntun %d", "Score %d  ·  récompense %d pièces · série %d"),
    ("Next event: %s in %d days", "அடுத்த நிகழ்வு: %s, %d நாட்களில்", "अगला इवेंट: %s, %d दिनों में", "Próximo evento: %s en %d días", "Próximo evento: %s em %d dias", "Acara berikutnya: %s dalam %d hari", "Prochain événement : %s dans %d jours"),
    ("%s  ·  %d days left", "%s  ·  இன்னும் %d நாட்கள்", "%s  ·  %d दिन बाकी", "%s  ·  quedan %d días", "%s  ·  faltam %d dias", "%s  ·  sisa %d hari", "%s  ·  encore %d jours"),
    ("%d points%s", "%d புள்ளிகள்%s", "%d अंक%s", "%d puntos%s", "%d pontos%s", "%d poin%s", "%d points%s"),
    ("  ·  Event badge earned!", "  ·  நிகழ்வு பதக்கம் பெற்றீர்கள்!", "  ·  इवेंट बैज मिला!", "  ·  ¡Insignia del evento conseguida!", "  ·  Emblema do evento conquistado!", "  ·  Lencana acara didapat!", "  ·  Badge de l'événement obtenu !"),
    ("Easy", "எளிது", "आसान", "Fácil", "Fácil", "Mudah", "Facile"),
    ("Normal", "சாதாரணம்", "सामान्य", "Normal", "Normal", "Normal", "Normal"),
    ("Hard", "கடினம்", "कठिन", "Difícil", "Difícil", "Sulit", "Difficile"),
    ("Language", "மொழி", "भाषा", "Idioma", "Idioma", "Bahasa", "Langue"),
    ("Auto: %s", "தானியங்கி: %s", "स्वचालित: %s", "Auto: %s", "Automático: %s", "Otomatis: %s", "Auto : %s"),
    # seasonal events
    ("Winter Festival", "குளிர்கால விழா", "शीतकालीन उत्सव", "Festival de invierno", "Festival de Inverno", "Festival Musim Dingin", "Festival d'hiver"),
    ("Spring Bloom", "வசந்த மலர்ச்சி", "वसंत बहार", "Floración de primavera", "Florada de Primavera", "Mekar Musim Semi", "Floraison du printemps"),
    ("Summer Splash", "கோடை கொண்டாட்டம்", "गर्मी की मस्ती", "Chapuzón de verano", "Mergulho de Verão", "Percikan Musim Panas", "Plongeon d'été"),
    ("Festival of Lights", "ஒளித் திருவிழா", "रोशनी का त्योहार", "Festival de las luces", "Festival das Luzes", "Festival Cahaya", "Fête des lumières"),
    ("Snow on the arcade! Every run adds festival points.", "ஆர்கேடில் பனி! ஒவ்வொரு ஓட்டமும் விழாப் புள்ளிகளைச் சேர்க்கும்.", "आर्केड पर बर्फ! हर दौड़ उत्सव अंक जोड़ती है।", "¡Nieve en el arcade! Cada partida suma puntos del festival.", "Neve no fliperama! Cada partida soma pontos do festival.", "Salju di arkade! Setiap putaran menambah poin festival.", "De la neige sur l'arcade ! Chaque partie ajoute des points de festival."),
    ("Flowers everywhere. Play any mode to grow your bloom points.", "எங்கும் மலர்கள். எந்த முறையிலும் விளையாடி மலர்ப் புள்ளிகளை வளர்த்திடுங்கள்.", "हर जगह फूल। अपने बहार अंक बढ़ाने के लिए कोई भी मोड खेलें।", "Flores por todas partes. Juega cualquier modo para sumar puntos de floración.", "Flores por toda parte. Jogue qualquer modo para somar pontos de florada.", "Bunga di mana-mana. Mainkan mode apa saja untuk menambah poin mekar.", "Des fleurs partout. Joue à n'importe quel mode pour gagner des points de floraison."),
    ("Hot days, high scores. Every run counts toward the splash.", "வெப்பமான நாட்கள், அதிக மதிப்பெண்கள். ஒவ்வொரு ஓட்டமும் கணக்கில் சேரும்.", "गर्म दिन, ऊँचे स्कोर। हर दौड़ गिनी जाती है।", "Días calurosos, puntuaciones altas. Cada partida cuenta.", "Dias quentes, pontuações altas. Cada partida conta.", "Hari panas, skor tinggi. Setiap putaran dihitung.", "Journées chaudes, gros scores. Chaque partie compte."),
    ("Lamps and fireworks. Light all three lamps with points from any run.", "விளக்குகளும் வாணவேடிக்கைகளும். எந்த ஓட்டத்தின் புள்ளிகளாலும் மூன்று விளக்குகளையும் ஏற்றுங்கள்.", "दीये और आतिशबाज़ी। किसी भी दौड़ के अंकों से तीनों दीये जलाइए।", "Faroles y fuegos artificiales. Enciende los tres faroles con puntos de cualquier partida.", "Lamparinas e fogos. Acenda as três lamparinas com pontos de qualquer partida.", "Lampu dan kembang api. Nyalakan ketiga lampu dengan poin dari putaran mana pun.", "Lampes et feux d'artifice. Allume les trois lampes avec les points de n'importe quelle partie."),
    # pause / game over / tutorial / HUD
    ("Paused", "இடைநிறுத்தம்", "रुका हुआ", "En pausa", "Pausado", "Dijeda", "En pause"),
    ("Resume", "தொடர்", "जारी रखें", "Continuar", "Continuar", "Lanjutkan", "Reprendre"),
    ("Restart", "மீண்டும் தொடங்கு", "फिर से शुरू", "Reiniciar", "Reiniciar", "Mulai ulang", "Recommencer"),
    ("Restart run?", "மீண்டும் தொடங்கவா?", "दौड़ फिर से शुरू करें?", "¿Reiniciar la partida?", "Reiniciar a partida?", "Mulai ulang putaran?", "Recommencer la partie ?"),
    ("Your current score will be lost.", "தற்போதைய மதிப்பெண் இழக்கப்படும்.", "आपका मौजूदा स्कोर खो जाएगा।", "Perderás la puntuación actual.", "Sua pontuação atual será perdida.", "Skor saat ini akan hilang.", "Ton score actuel sera perdu."),
    ("Quit to menu", "மெனுவுக்கு வெளியேறு", "मेनू पर जाएँ", "Salir al menú", "Sair para o menu", "Keluar ke menu", "Quitter vers le menu"),
    ("Quit this run?", "இந்த ஓட்டத்தை விடவா?", "यह दौड़ छोड़ें?", "¿Abandonar la partida?", "Sair desta partida?", "Keluar dari putaran ini?", "Quitter cette partie ?"),
    ("Your score won't be saved.", "உங்கள் மதிப்பெண் சேமிக்கப்படாது.", "आपका स्कोर सेव नहीं होगा।", "Tu puntuación no se guardará.", "Sua pontuação não será salva.", "Skor tidak akan disimpan.", "Ton score ne sera pas enregistré."),
    ("Quit", "வெளியேறு", "छोड़ें", "Salir", "Sair", "Keluar", "Quitter"),
    ("Cancel", "ரத்து", "रद्द करें", "Cancelar", "Cancelar", "Batal", "Annuler"),
    ("Game over", "ஆட்டம் முடிந்தது", "खेल खत्म", "Fin de la partida", "Fim de jogo", "Permainan selesai", "Partie terminée"),
    ("Best  %d", "சிறந்தது  %d", "सर्वश्रेष्ठ  %d", "Mejor  %d", "Melhor  %d", "Terbaik  %d", "Record  %d"),
    ("+%d coins", "+%d நாணயங்கள்", "+%d सिक्के", "+%d monedas", "+%d moedas", "+%d koin", "+%d pièces"),
    ("Daily challenge complete!  +%d", "தினசரி சவால் முடிந்தது!  +%d", "दैनिक चुनौती पूरी!  +%d", "¡Reto diario completado!  +%d", "Desafio diário concluído!  +%d", "Tantangan harian selesai!  +%d", "Défi du jour réussi !  +%d"),
    ("Daily target: %d", "தினசரி இலக்கு: %d", "दैनिक लक्ष्य: %d", "Objetivo diario: %d", "Meta diária: %d", "Target harian: %d", "Objectif du jour : %d"),
    ("  (already done today)", "  (இன்று ஏற்கனவே முடிந்தது)", "  (आज पहले ही हो चुका)", "  (ya hecho hoy)", "  (já feito hoje)", "  (sudah selesai hari ini)", "  (déjà fait aujourd'hui)"),
    ("Double coins (optional ad)", "இரட்டிப்பு நாணயங்கள் (விருப்ப விளம்பரம்)", "दोगुने सिक्के (वैकल्पिक विज्ञापन)", "Monedas dobles (anuncio opcional)", "Moedas em dobro (anúncio opcional)", "Koin ganda (iklan opsional)", "Pièces doublées (pub facultative)"),
    ("Next level", "அடுத்த நிலை", "अगला स्तर", "Siguiente nivel", "Próximo nível", "Level berikutnya", "Niveau suivant"),
    ("Retry", "மீண்டும் முயல்", "फिर कोशिश करें", "Reintentar", "Tentar de novo", "Coba lagi", "Réessayer"),
    ("Play again", "மீண்டும் விளையாடு", "फिर से खेलें", "Jugar otra vez", "Jogar de novo", "Main lagi", "Rejouer"),
    ("Menu", "மெனு", "मेनू", "Menú", "Menu", "Menu", "Menu"),
    ("Continue", "தொடர்க", "जारी रखें", "Continuar", "Continuar", "Lanjut", "Continuer"),
    ("Difficulty", "கடினநிலை", "कठिनाई", "Dificultad", "Dificuldade", "Tingkat kesulitan", "Difficulté"),
    ("Event reward", "நிகழ்வுப் பரிசு", "इवेंट इनाम", "Premio del evento", "Prêmio do evento", "Hadiah acara", "Récompense d'événement"),
    ("Mission complete", "பணி முடிந்தது", "मिशन पूरा", "Misión completada", "Missão concluída", "Misi selesai", "Mission accomplie"),
    ("%s points", "%s புள்ளிகள்", "%s अंक", "Puntos de %s", "Pontos de %s", "Poin %s", "Points %s"),
    ("Score", "மதிப்பெண்", "स्कोर", "Puntos", "Pontos", "Skor", "Score"),
    ("Controls: %s", "கட்டுப்பாடுகள்: %s", "नियंत्रण: %s", "Controles: %s", "Controles: %s", "Kontrol: %s", "Commandes : %s"),
    ("Back", "பின்", "पीछे", "Atrás", "Voltar", "Kembali", "Retour"),
    ("Next", "அடுத்து", "आगे", "Siguiente", "Próximo", "Berikutnya", "Suivant"),
    ("Skip tutorial", "பயிற்சியைத் தவிர்", "ट्यूटोरियल छोड़ें", "Saltar tutorial", "Pular tutorial", "Lewati tutorial", "Passer le tutoriel"),
    ("Let's go!", "போகலாம்!", "चलो चलें!", "¡Vamos!", "Vamos lá!", "Ayo!", "C'est parti !"),
    ("Done", "முடிந்தது", "हो गया", "Hecho", "Pronto", "Selesai", "Terminé"),
    # skins / upgrades / scores / achievements screens
    ("Skins & rewards", "தோற்றங்களும் பரிசுகளும்", "स्किन और इनाम", "Aspectos y premios", "Visuais e prêmios", "Skin & hadiah", "Apparences et récompenses"),
    ("Equipped", "பயன்பாட்டில்", "लगाया गया", "Equipado", "Equipado", "Terpasang", "Équipé"),
    ("Tap to equip", "பயன்படுத்தத் தட்டவும்", "लगाने के लिए टैप करें", "Toca para equipar", "Toque para equipar", "Ketuk untuk memasang", "Touche pour équiper"),
    ("Watch", "பார்", "देखें", "Ver", "Assistir", "Tonton", "Regarder"),
    ("Bonus coins", "கூடுதல் நாணயங்கள்", "बोनस सिक्के", "Monedas extra", "Moedas bônus", "Koin bonus", "Pièces bonus"),
    ("Ad not available right now", "இப்போது விளம்பரம் கிடைக்கவில்லை", "अभी विज्ञापन उपलब्ध नहीं है", "Anuncio no disponible ahora", "Anúncio indisponível agora", "Iklan belum tersedia", "Pub indisponible pour le moment"),
    ("Optional: watch a short ad for +%d coins (%d left today)", "விருப்பம்: சிறு விளம்பரம் பார்த்து +%d நாணயங்கள் பெறுங்கள் (இன்று %d மீதம்)", "वैकल्पिक: +%d सिक्कों के लिए छोटा विज्ञापन देखें (आज %d बाकी)", "Opcional: mira un anuncio corto por +%d monedas (quedan %d hoy)", "Opcional: assista a um anúncio curto por +%d moedas (restam %d hoje)", "Opsional: tonton iklan singkat untuk +%d koin (sisa %d hari ini)", "Facultatif : regarde une courte pub pour +%d pièces (%d restantes aujourd'hui)"),
    ("You need %d more coins", "இன்னும் %d நாணயங்கள் தேவை", "आपको %d और सिक्के चाहिए", "Te faltan %d monedas", "Faltam %d moedas", "Butuh %d koin lagi", "Il te manque %d pièces"),
    ("Unlock", "திற", "अनलॉक करें", "Desbloquear", "Desbloquear", "Buka", "Débloquer"),
    ("Unlock %s?", "%s திறக்கவா?", "%s अनलॉक करें?", "¿Desbloquear %s?", "Desbloquear %s?", "Buka %s?", "Débloquer %s ?"),
    ("Spend %d coins on this cosmetic.", "இதற்கு %d நாணயங்களைச் செலவிடுங்கள்.", "इस कॉस्मेटिक पर %d सिक्के खर्च करें।", "Gasta %d monedas en este cosmético.", "Gaste %d moedas neste item visual.", "Habiskan %d koin untuk kosmetik ini.", "Dépense %d pièces pour cet objet."),
    ("Unlocked %s", "%s திறக்கப்பட்டது", "%s अनलॉक हुआ", "%s desbloqueado", "%s desbloqueado", "%s terbuka", "%s débloqué"),
    ("This game has no skins yet.", "இந்த ஆட்டத்தில் இன்னும் தோற்றங்கள் இல்லை.", "इस खेल में अभी कोई स्किन नहीं है।", "Este juego aún no tiene aspectos.", "Este jogo ainda não tem visuais.", "Game ini belum punya skin.", "Ce jeu n'a pas encore d'apparences."),
    ("Upgrades are permanent. Earn coins by playing. No purchase needed.", "மேம்பாடுகள் நிரந்தரமானவை. விளையாடி நாணயங்கள் சம்பாதியுங்கள். வாங்க வேண்டியதில்லை.", "अपग्रेड स्थायी हैं। खेलकर सिक्के कमाइए। कुछ खरीदने की ज़रूरत नहीं।", "Las mejoras son permanentes. Gana monedas jugando. Sin compras.", "As melhorias são permanentes. Ganhe moedas jogando. Sem compras.", "Peningkatan bersifat permanen. Dapatkan koin dengan bermain. Tanpa pembelian.", "Les améliorations sont permanentes. Gagne des pièces en jouant. Aucun achat requis."),
    ("%s is fully upgraded", "%s முழுமையாக மேம்படுத்தப்பட்டது", "%s पूरी तरह अपग्रेड है", "%s está al máximo", "%s está no máximo", "%s sudah maksimal", "%s est au maximum"),
    ("%s level %d", "%s நிலை %d", "%s स्तर %d", "%s nivel %d", "%s nível %d", "%s level %d", "%s niveau %d"),
    ("Levels", "நிலைகள்", "स्तर", "Niveles", "Níveis", "Level", "Niveaux"),
    ("No scores yet. Play a round to set the first record!", "இன்னும் மதிப்பெண்கள் இல்லை. முதல் சாதனைக்கு ஒரு சுற்று விளையாடுங்கள்!", "अभी कोई स्कोर नहीं। पहला रिकॉर्ड बनाने के लिए एक राउंड खेलें!", "Aún no hay récords. ¡Juega una ronda para marcar el primero!", "Ainda sem recordes. Jogue uma rodada para marcar o primeiro!", "Belum ada skor. Main satu putaran untuk rekor pertama!", "Pas encore de score. Joue une partie pour établir le premier record !"),
    ("No achievements yet.", "இன்னும் சாதனைகள் இல்லை.", "अभी कोई उपलब्धि नहीं।", "Aún no hay logros.", "Ainda sem conquistas.", "Belum ada pencapaian.", "Pas encore de succès."),
    # --- Retro Highway: hub, modes, instructions ----------------------------
    ("Weave through traffic, skim past for near-miss bonuses and drive into the night.", "போக்குவரத்தில் நெளிந்து ஓட்டுங்கள், மயிரிழையில் கடந்து போனஸ் பெறுங்கள், இரவுக்குள் பயணியுங்கள்.", "ट्रैफ़िक में से निकलिए, बाल-बाल बचकर बोनस पाइए और रात में ड्राइव कीजिए।", "Esquiva el tráfico, roza a los coches para ganar bonus y conduce hacia la noche.", "Desvie do trânsito, passe raspando para ganhar bônus e dirija noite adentro.", "Menyelip di antara lalu lintas, nyaris bersenggolan demi bonus, dan melaju menembus malam.", "Faufile-toi dans la circulation, frôle les voitures pour des bonus et roule jusque dans la nuit."),
    ("Endless", "முடிவற்றது", "अंतहीन", "Sin fin", "Infinito", "Tanpa akhir", "Sans fin"),
    ("City, desert, coast and forest, then day turns to night.", "நகரம், பாலைவனம், கடற்கரை, காடு; பிறகு பகல் இரவாகும்.", "शहर, रेगिस्तान, तट और जंगल, फिर दिन रात में बदलता है।", "Ciudad, desierto, costa y bosque, y luego el día se hace noche.", "Cidade, deserto, litoral e floresta, depois o dia vira noite.", "Kota, gurun, pantai, dan hutan, lalu siang berganti malam.", "Ville, désert, côte et forêt, puis le jour laisse place à la nuit."),
    ("Night drive", "இரவுப் பயணம்", "रात की ड्राइव", "Conducción nocturna", "Direção noturna", "Berkendara malam", "Conduite de nuit"),
    ("Always night, with headlights only. Points x1.5.", "எப்போதும் இரவு, முகப்பு விளக்குகள் மட்டும். புள்ளிகள் x1.5.", "हमेशा रात, सिर्फ़ हेडलाइट। अंक x1.5।", "Siempre de noche, solo con faros. Puntos x1,5.", "Sempre à noite, só com faróis. Pontos x1,5.", "Selalu malam, hanya lampu depan. Poin x1,5.", "Toujours la nuit, phares seulement. Points x1,5."),
    ("Time trial", "நேரப் போட்டி", "टाइम ट्रायल", "Contrarreloj", "Contra o relógio", "Uji waktu", "Contre-la-montre"),
    ("Race 3,000 m against the clock. Checkpoints add time; crashes cost time. Finish to bank a time bonus.", "கடிகாரத்துக்கு எதிராக 3,000 மீ ஓடுங்கள். சோதனைச் சாவடிகள் நேரம் சேர்க்கும்; மோதல்கள் நேரம் குறைக்கும். முடித்தால் நேர போனஸ் கிடைக்கும்.", "घड़ी के ख़िलाफ़ 3,000 मी दौड़िए। चेकपॉइंट समय बढ़ाते हैं; टक्कर समय घटाती है। पूरा करने पर समय बोनस मिलता है।", "Corre 3.000 m contra el reloj. Los puntos de control suman tiempo; los choques lo restan. Termina para ganar un bonus de tiempo.", "Corra 3.000 m contra o relógio. Postos de controle somam tempo; batidas tiram tempo. Termine para ganhar um bônus de tempo.", "Balapan 3.000 m melawan waktu. Pos pemeriksaan menambah waktu; tabrakan mengurangi waktu. Selesaikan untuk bonus waktu.", "Parcours 3 000 m contre la montre. Les points de contrôle ajoutent du temps, les accidents en retirent. Termine pour empocher un bonus de temps."),
    ("Police chase", "காவல் துரத்தல்", "पुलिस पीछा", "Persecución policial", "Perseguição policial", "Kejaran polisi", "Course-poursuite"),
    ("A patrol car is on your tail. Near misses and boosting shake it off. Points x1.2.", "ஒரு ரோந்து வண்டி பின்தொடர்கிறது. மயிரிழை தப்பல்களும் வேகமும் அதை விலக்கும். புள்ளிகள் x1.2.", "पुलिस गाड़ी पीछे है। बाल-बाल बचना और बूस्ट उसे पीछे छोड़ते हैं। अंक x1.2।", "Un coche patrulla te persigue. Los roces y el turbo te ayudan a escapar. Puntos x1,2.", "Uma viatura está na sua cola. Passar raspando e acelerar ajudam a fugir. Pontos x1,2.", "Mobil patroli membuntutimu. Nyaris bersenggolan dan ngebut membuatmu lolos. Poin x1,2.", "Une voiture de police te colle. Frôler les voitures et accélérer te permet de la semer. Points x1,2."),
    ("Two-way", "இருவழி", "दोतरफ़ा", "Doble sentido", "Mão dupla", "Dua arah", "Double sens"),
    ("The left lanes carry oncoming traffic. Drive against it for double distance points and bigger near misses.", "இடது பாதைகளில் எதிர் வாகனங்கள் வரும். அவற்றுக்கு எதிராக ஓட்டினால் இரட்டை தூரப் புள்ளிகளும் பெரிய போனஸும் கிடைக்கும்.", "बाईं लेनों में सामने से ट्रैफ़िक आता है। उसके ख़िलाफ़ चलाने पर दोगुने दूरी अंक और बड़े बोनस मिलते हैं।", "Los carriles izquierdos llevan tráfico en sentido contrario. Conduce en ellos para doblar los puntos de distancia y ganar roces mayores.", "As faixas da esquerda têm trânsito na contramão. Dirija nelas para dobrar os pontos de distância e ganhar bônus maiores.", "Lajur kiri berisi lalu lintas berlawanan. Melaju di sana memberi poin jarak ganda dan bonus nyaris lebih besar.", "Les voies de gauche sont à contresens. Roule dedans pour doubler les points de distance et des frôlements plus payants."),
    ("Career", "தொழில்", "करियर", "Carrera", "Carreira", "Karier", "Carrière"),
    ("30 missions in a fixed order across every mode. Coins for each, a new vehicle every 10.", "எல்லா முறைகளிலும் வரிசையாக 30 பணிகள். ஒவ்வொன்றுக்கும் நாணயங்கள், ஒவ்வொரு 10க்கும் புதிய வாகனம்.", "हर मोड में तय क्रम से 30 मिशन। हर एक पर सिक्के, हर 10 पर नई गाड़ी।", "30 misiones en orden por todos los modos. Monedas en cada una y un vehículo nuevo cada 10.", "30 missões em ordem por todos os modos. Moedas em cada uma e um veículo novo a cada 10.", "30 misi berurutan di semua mode. Koin untuk tiap misi, kendaraan baru tiap 10 misi.", "30 missions dans un ordre fixe sur tous les modes. Des pièces à chaque fois, un nouveau véhicule toutes les 10."),
    ("Change lanes", "பாதை மாற்று", "लेन बदलें", "Cambiar de carril", "Mudar de faixa", "Pindah lajur", "Changer de voie"),
    ("Swipe left or right to switch lanes. Tilt steering can be turned on in Settings.", "பாதை மாற இடது அல்லது வலது பக்கம் தேய்க்கவும். சாய்வு திசைமாற்றத்தை அமைப்புகளில் இயக்கலாம்.", "लेन बदलने के लिए बाएँ या दाएँ स्वाइप करें। टिल्ट स्टीयरिंग सेटिंग्स में चालू कर सकते हैं।", "Desliza a la izquierda o a la derecha para cambiar de carril. Puedes activar la dirección por inclinación en Ajustes.", "Deslize para a esquerda ou direita para mudar de faixa. A direção por inclinação pode ser ativada em Configurações.", "Geser ke kiri atau kanan untuk pindah lajur. Kemudi miring bisa dinyalakan di Pengaturan.", "Glisse à gauche ou à droite pour changer de voie. La direction par inclinaison s'active dans les Réglages."),
    ("Boost", "வேகம்", "बूस्ट", "Turbo", "Turbo", "Turbo", "Turbo"),
    ("Press and hold the screen to accelerate. Distance points double while boosting.", "வேகமெடுக்க திரையை அழுத்திப் பிடிக்கவும். வேகத்தின்போது தூரப் புள்ளிகள் இரட்டிப்பாகும்.", "तेज़ करने के लिए स्क्रीन दबाकर रखें। बूस्ट के दौरान दूरी अंक दोगुने होते हैं।", "Mantén pulsada la pantalla para acelerar. Los puntos de distancia se duplican con el turbo.", "Toque e segure a tela para acelerar. Os pontos de distância dobram no turbo.", "Tekan dan tahan layar untuk mempercepat. Poin jarak berlipat dua saat turbo.", "Maintiens l'écran pour accélérer. Les points de distance doublent pendant le turbo."),
    ("Near misses", "மயிரிழை தப்பல்கள்", "बाल-बाल बचाव", "Roces", "Raspões", "Nyaris tabrakan", "Frôlements"),
    ("Pass right next to a car without touching it for a +50 bonus.", "ஒரு காரைத் தொடாமல் அதன் அருகே கடந்தால் +50 போனஸ்.", "किसी कार को छुए बिना उसके ठीक पास से निकलें और +50 बोनस पाएँ।", "Pasa justo al lado de un coche sin tocarlo para ganar +50.", "Passe colado a um carro sem tocar nele para ganhar +50.", "Lewati mobil dari jarak dekat tanpa menyentuhnya untuk bonus +50.", "Passe tout près d'une voiture sans la toucher pour un bonus de +50."),
    ("Reach the 3,000 m flag before the clock runs out. Each checkpoint gate adds time and a crash costs 5 s. Your score is the distance plus a finish bonus of 2,000 + 50 per second left.", "நேரம் முடியும் முன் 3,000 மீ கொடியை அடையுங்கள். ஒவ்வொரு சோதனை வாயிலும் நேரம் சேர்க்கும், ஒரு மோதல் 5 வி குறைக்கும். மதிப்பெண் = தூரம் + முடிவு போனஸ் 2,000 + மீதமுள்ள ஒவ்வொரு விநாடிக்கும் 50.", "घड़ी खत्म होने से पहले 3,000 मी के झंडे तक पहुँचें। हर चेकपॉइंट गेट समय बढ़ाता है और टक्कर से 5 से कटते हैं। स्कोर = दूरी + फ़िनिश बोनस 2,000 + हर बचे सेकंड के 50।", "Llega a la bandera de 3.000 m antes de que se acabe el tiempo. Cada punto de control suma tiempo y un choque resta 5 s. Tu puntuación es la distancia más un bonus de 2.000 + 50 por segundo restante.", "Chegue à bandeira de 3.000 m antes de o tempo acabar. Cada posto de controle soma tempo e uma batida tira 5 s. Sua pontuação é a distância mais um bônus de 2.000 + 50 por segundo restante.", "Capai bendera 3.000 m sebelum waktu habis. Tiap gerbang pemeriksaan menambah waktu dan tabrakan mengurangi 5 dtk. Skormu adalah jarak ditambah bonus 2.000 + 50 per detik tersisa.", "Atteins le drapeau des 3 000 m avant la fin du chrono. Chaque porte de contrôle ajoute du temps et un accident coûte 5 s. Ton score est la distance plus un bonus d'arrivée de 2 000 + 50 par seconde restante."),
    ("The patrol car closes in all the time. Boost and skim past traffic for near misses to pull away. If it catches you, you're busted.", "ரோந்து வண்டி தொடர்ந்து நெருங்குகிறது. விலகிச் செல்ல வேகமெடுத்து, வாகனங்களை மயிரிழையில் கடந்திடுங்கள். பிடிபட்டால் ஆட்டம் முடியும்.", "पुलिस गाड़ी लगातार पास आती है। दूर जाने के लिए बूस्ट करें और ट्रैफ़िक के पास से निकलें। पकड़े गए तो खेल खत्म।", "El coche patrulla se acerca sin parar. Usa el turbo y roza el tráfico para alejarte. Si te alcanza, te detienen.", "A viatura chega cada vez mais perto. Acelere e passe raspando no trânsito para se afastar. Se ela te alcançar, você foi pego.", "Mobil patroli terus mendekat. Gunakan turbo dan nyaris bersenggolan dengan kendaraan untuk menjauh. Jika tertangkap, kamu kalah.", "La voiture de police se rapproche sans cesse. Accélère et frôle la circulation pour t'échapper. Si elle te rattrape, tu es arrêté."),
    ("The two left lanes carry oncoming traffic, which closes in fast. Driving in them doubles distance points and near misses there are worth +100.", "இடது இரண்டு பாதைகளிலும் எதிர் வாகனங்கள் வேகமாக வரும். அவற்றில் ஓட்டினால் தூரப் புள்ளிகள் இரட்டிப்பு, அங்கே மயிரிழை தப்பல் +100.", "बाईं दो लेनों में सामने से तेज़ ट्रैफ़िक आता है। उनमें चलाने पर दूरी अंक दोगुने और वहाँ बाल-बाल बचने पर +100।", "Los dos carriles izquierdos llevan tráfico en contra que se acerca rápido. Conducir en ellos duplica los puntos de distancia y los roces allí valen +100.", "As duas faixas da esquerda têm trânsito na contramão, que chega rápido. Dirigir nelas dobra os pontos de distância e os raspões ali valem +100.", "Dua lajur kiri berisi lalu lintas berlawanan yang mendekat cepat. Melaju di sana menggandakan poin jarak dan nyaris tabrakan di sana bernilai +100.", "Les deux voies de gauche sont à contresens et la circulation arrive vite. Y rouler double les points de distance et les frôlements y valent +100."),
    ("Play 30 missions in order from the Career card. Each mission has one goal in one mode. Clear it to earn coins and open the next one.", "தொழில் அட்டையிலிருந்து 30 பணிகளை வரிசையாக விளையாடுங்கள். ஒவ்வொரு பணிக்கும் ஒரு முறையில் ஒரு இலக்கு. முடித்தால் நாணயங்களும் அடுத்த பணியும் கிடைக்கும்.", "करियर कार्ड से 30 मिशन क्रम से खेलें। हर मिशन में एक मोड में एक लक्ष्य है। पूरा करके सिक्के कमाइए और अगला खोलिए।", "Juega 30 misiones en orden desde la tarjeta Carrera. Cada misión tiene un objetivo en un modo. Supérala para ganar monedas y abrir la siguiente.", "Jogue 30 missões em ordem pelo cartão Carreira. Cada missão tem uma meta em um modo. Cumpra para ganhar moedas e abrir a próxima.", "Mainkan 30 misi berurutan dari kartu Karier. Setiap misi punya satu tujuan di satu mode. Selesaikan untuk mendapat koin dan membuka misi berikutnya.", "Joue 30 missions dans l'ordre depuis la carte Carrière. Chaque mission a un objectif dans un mode. Réussis-la pour gagner des pièces et débloquer la suivante."),
    ("Coins & upgrades", "நாணயங்களும் மேம்பாடுகளும்", "सिक्के और अपग्रेड", "Monedas y mejoras", "Moedas e melhorias", "Koin & peningkatan", "Pièces et améliorations"),
    ("Collect coins on the road. Spend them on 37 vehicles in the garage (each with its own top speed, acceleration, grip and size) and on Handling, Magnet, Armor and Coin value upgrades.", "சாலையில் நாணயங்களைச் சேகரியுங்கள். கேரேஜில் உள்ள 37 வாகனங்களுக்கும் (ஒவ்வொன்றுக்கும் தனி வேகம், முடுக்கம், பிடிப்பு, அளவு) கையாளுதல், காந்தம், கவசம், நாணய மதிப்பு மேம்பாடுகளுக்கும் செலவிடுங்கள்.", "सड़क पर सिक्के इकट्ठा करें। उन्हें गैराज की 37 गाड़ियों (हर एक की अपनी टॉप स्पीड, रफ़्तार, पकड़ और आकार) और हैंडलिंग, मैग्नेट, कवच और सिक्का मूल्य अपग्रेड पर खर्च करें।", "Recoge monedas en la carretera. Gástalas en 37 vehículos del garaje (cada uno con su velocidad, aceleración, agarre y tamaño) y en las mejoras de Manejo, Imán, Blindaje y Valor de moneda.", "Pegue moedas na estrada. Gaste em 37 veículos da garagem (cada um com velocidade, aceleração, aderência e tamanho próprios) e nas melhorias de Dirigibilidade, Ímã, Blindagem e Valor da moeda.", "Kumpulkan koin di jalan. Belanjakan untuk 37 kendaraan di garasi (masing-masing dengan kecepatan, akselerasi, cengkeraman, dan ukuran sendiri) dan peningkatan Kendali, Magnet, Pelindung, dan Nilai koin.", "Ramasse des pièces sur la route. Dépense-les pour 37 véhicules au garage (chacun avec sa vitesse, son accélération, son adhérence et sa taille) et pour les améliorations Maniabilité, Aimant, Blindage et Valeur des pièces."),
    ("Swipe, hold to boost, optional tilt", "தேய்த்தல், வேகத்துக்கு அழுத்திப் பிடித்தல், விருப்பச் சாய்வு", "स्वाइप, बूस्ट के लिए दबाए रखें, वैकल्पिक टिल्ट", "Desliza, mantén para el turbo, inclinación opcional", "Deslize, segure para o turbo, inclinação opcional", "Geser, tahan untuk turbo, kemiringan opsional", "Glisser, maintenir pour le turbo, inclinaison en option"),
    ("Garage", "கேரேஜ்", "गैराज", "Garaje", "Garagem", "Garasi", "Garage"),
    ("Paint", "வண்ணம்", "पेंट", "Pintura", "Pintura", "Cat", "Peinture"),
    ("Wheels", "சக்கரங்கள்", "पहिए", "Ruedas", "Rodas", "Roda", "Roues"),
    ("Factory", "தொழிற்சாலை", "फ़ैक्टरी", "De fábrica", "De fábrica", "Bawaan pabrik", "D'usine"),
    ("Cherry", "செர்ரி", "चेरी", "Cereza", "Cereja", "Ceri", "Cerise"),
    ("Mint", "புதினா", "पुदीना", "Menta", "Menta", "Mint", "Menthe"),
    ("Midnight", "நள்ளிரவு", "आधी रात", "Medianoche", "Meia-noite", "Tengah malam", "Minuit"),
    ("Sunburst", "சூரியக்கதிர்", "सूर्य किरण", "Destello solar", "Raio de sol", "Pancaran surya", "Soleil éclatant"),
    ("Chrome", "குரோம்", "क्रोम", "Cromo", "Cromado", "Krom", "Chrome"),
    ("Flames", "தீப்பிழம்புகள்", "लपटें", "Llamas", "Chamas", "Api", "Flammes"),
    ("Standard", "சாதாரணம்", "मानक", "Estándar", "Padrão", "Standar", "Standard"),
    ("Chrome rims", "குரோம் விளிம்புகள்", "क्रोम रिम", "Llantas cromadas", "Rodas cromadas", "Pelek krom", "Jantes chromées"),
    ("Gold rims", "தங்க விளிம்புகள்", "सुनहरे रिम", "Llantas doradas", "Rodas douradas", "Pelek emas", "Jantes dorées"),
    ("Whitewalls", "வெள்ளைச் சுவர் டயர்கள்", "सफ़ेद किनारे वाले टायर", "Bandas blancas", "Faixa branca", "Ban dinding putih", "Flancs blancs"),
    ("Neon glow", "நியான் ஒளி", "नियॉन चमक", "Brillo neón", "Brilho neon", "Cahaya neon", "Lueur néon"),
    ("Handling", "கையாளுதல்", "हैंडलिंग", "Manejo", "Dirigibilidade", "Kendali", "Maniabilité"),
    ("Faster lane changes.", "வேகமான பாதை மாற்றம்.", "तेज़ लेन बदलाव।", "Cambios de carril más rápidos.", "Troca de faixa mais rápida.", "Pindah lajur lebih cepat.", "Changements de voie plus rapides."),
    ("Coin magnet", "நாணயக் காந்தம்", "सिक्का मैग्नेट", "Imán de monedas", "Ímã de moedas", "Magnet koin", "Aimant à pièces"),
    ("Pull in coins from nearby lanes.", "அருகிலுள்ள பாதைகளிலிருந்து நாணயங்களை ஈர்க்கும்.", "पास की लेनों से सिक्के खींचें।", "Atrae monedas de los carriles cercanos.", "Puxa moedas das faixas próximas.", "Menarik koin dari lajur terdekat.", "Attire les pièces des voies voisines."),
    ("Armor", "கவசம்", "कवच", "Blindaje", "Blindagem", "Pelindung", "Blindage"),
    ("Start each run with a shield that absorbs one crash.", "ஒவ்வொரு ஓட்டத்தையும் ஒரு மோதலைத் தாங்கும் கவசத்துடன் தொடங்குங்கள்.", "हर दौड़ एक ढाल के साथ शुरू करें जो एक टक्कर झेल लेती है।", "Empieza cada partida con un escudo que aguanta un choque.", "Comece cada partida com um escudo que aguenta uma batida.", "Mulai setiap putaran dengan perisai yang menahan satu tabrakan.", "Commence chaque partie avec un bouclier qui encaisse un accident."),
    ("Coin value", "நாணய மதிப்பு", "सिक्का मूल्य", "Valor de moneda", "Valor da moeda", "Nilai koin", "Valeur des pièces"),
    ("+25% coins per pickup.", "ஒவ்வொரு எடுப்பிலும் +25% நாணயங்கள்.", "हर सिक्के पर +25%।", "+25 % de monedas por recogida.", "+25% de moedas por coleta.", "+25% koin per ambilan.", "+25 % de pièces par ramassage."),
    ("Drive 2,000 m in one run", "ஒரே ஓட்டத்தில் 2,000 மீ ஓட்டுங்கள்", "एक दौड़ में 2,000 मी चलाएँ", "Conduce 2.000 m en una partida", "Dirija 2.000 m em uma partida", "Melaju 2.000 m dalam satu putaran", "Parcours 2 000 m en une partie"),
    ("Collect 40 coins in one run", "ஒரே ஓட்டத்தில் 40 நாணயங்கள் சேகரியுங்கள்", "एक दौड़ में 40 सिक्के जमा करें", "Recoge 40 monedas en una partida", "Pegue 40 moedas em uma partida", "Kumpulkan 40 koin dalam satu putaran", "Ramasse 40 pièces en une partie"),
    ("Get 5 near misses in one run", "ஒரே ஓட்டத்தில் 5 மயிரிழை தப்பல்கள்", "एक दौड़ में 5 बार बाल-बाल बचें", "Logra 5 roces en una partida", "Faça 5 raspões em uma partida", "Dapatkan 5 nyaris tabrakan dalam satu putaran", "Réussis 5 frôlements en une partie"),
    ("Drive 10,000 m in total", "மொத்தம் 10,000 மீ ஓட்டுங்கள்", "कुल 10,000 मी चलाएँ", "Conduce 10.000 m en total", "Dirija 10.000 m no total", "Melaju total 10.000 m", "Parcours 10 000 m au total"),
    ("Drive 1,000 m at night in one run", "ஒரே ஓட்டத்தில் இரவில் 1,000 மீ ஓட்டுங்கள்", "एक दौड़ में रात में 1,000 मी चलाएँ", "Conduce 1.000 m de noche en una partida", "Dirija 1.000 m à noite em uma partida", "Melaju 1.000 m di malam hari dalam satu putaran", "Parcours 1 000 m de nuit en une partie"),
    ("50 near misses in total", "மொத்தம் 50 மயிரிழை தப்பல்கள்", "कुल 50 बार बाल-बाल बचाव", "50 roces en total", "50 raspões no total", "Total 50 nyaris tabrakan", "50 frôlements au total"),
    ("Drive 5,000 m in one run", "ஒரே ஓட்டத்தில் 5,000 மீ ஓட்டுங்கள்", "एक दौड़ में 5,000 मी चलाएँ", "Conduce 5.000 m en una partida", "Dirija 5.000 m em uma partida", "Melaju 5.000 m dalam satu putaran", "Parcours 5 000 m en une partie"),
    ("Finish a time trial", "ஒரு நேரப் போட்டியை முடியுங்கள்", "एक टाइम ट्रायल पूरा करें", "Termina una contrarreloj", "Termine uma corrida contra o relógio", "Selesaikan satu uji waktu", "Termine un contre-la-montre"),
    ("Stay free for 1,500 m in a police chase", "காவல் துரத்தலில் 1,500 மீ பிடிபடாமல் இருங்கள்", "पुलिस पीछे में 1,500 मी तक पकड़े न जाएँ", "Escapa durante 1.500 m en una persecución", "Fuja por 1.500 m em uma perseguição", "Bebas sejauh 1.500 m dalam kejaran polisi", "Reste libre 1 500 m pendant une course-poursuite"),
    ("License earned", "உரிமம் கிடைத்தது", "लाइसेंस मिला", "Carné conseguido", "Carteira conquistada", "SIM didapat", "Permis obtenu"),
    ("Finish your first drive.", "உங்கள் முதல் பயணத்தை முடியுங்கள்.", "अपनी पहली ड्राइव पूरी करें।", "Termina tu primer viaje.", "Termine sua primeira corrida.", "Selesaikan perjalanan pertamamu.", "Termine ta première course."),
    ("Road warrior", "சாலை வீரர்", "सड़क योद्धा", "Guerrero de la carretera", "Guerreiro da estrada", "Pendekar jalanan", "Guerrier de la route"),
    ("Drive 3,000 m in one run.", "ஒரே ஓட்டத்தில் 3,000 மீ ஓட்டுங்கள்.", "एक दौड़ में 3,000 मी चलाएँ।", "Conduce 3.000 m en una partida.", "Dirija 3.000 m em uma partida.", "Melaju 3.000 m dalam satu putaran.", "Parcours 3 000 m en une partie."),
    ("Close shave", "மயிரிழை", "बाल-बाल बचे", "Por los pelos", "Por um triz", "Nyaris sekali", "De justesse"),
    ("10 near misses in one run.", "ஒரே ஓட்டத்தில் 10 மயிரிழை தப்பல்கள்.", "एक दौड़ में 10 बार बाल-बाल बचाव।", "10 roces en una partida.", "10 raspões em uma partida.", "10 nyaris tabrakan dalam satu putaran.", "10 frôlements en une partie."),
    ("Own 3 vehicles.", "3 வாகனங்களை வைத்திருங்கள்.", "3 गाड़ियों के मालिक बनें।", "Ten 3 vehículos.", "Tenha 3 veículos.", "Miliki 3 kendaraan.", "Possède 3 véhicules."),
    ("Career driver", "தொழில் ஓட்டுநர்", "करियर ड्राइवर", "Piloto de carrera", "Piloto de carreira", "Pengemudi karier", "Pilote de carrière"),
    ("Complete 10 career missions.", "10 தொழில் பணிகளை முடியுங்கள்.", "10 करियर मिशन पूरे करें।", "Completa 10 misiones de carrera.", "Conclua 10 missões de carreira.", "Selesaikan 10 misi karier.", "Termine 10 missions de carrière."),
    ("Wrong way hero", "எதிர்த்திசை நாயகன்", "उल्टी दिशा का हीरो", "Héroe en contramano", "Herói da contramão", "Pahlawan arah berlawanan", "Héros à contresens"),
    ("Drive 1,000 m in oncoming lanes in one run.", "ஒரே ஓட்டத்தில் எதிர் பாதைகளில் 1,000 மீ ஓட்டுங்கள்.", "एक दौड़ में सामने वाली लेनों में 1,000 मी चलाएँ।", "Conduce 1.000 m en carriles contrarios en una partida.", "Dirija 1.000 m na contramão em uma partida.", "Melaju 1.000 m di lajur berlawanan dalam satu putaran.", "Parcours 1 000 m à contresens en une partie."),
    ("Night owl", "இரவுப் பறவை", "रात का उल्लू", "Ave nocturna", "Coruja da noite", "Burung hantu", "Oiseau de nuit"),
    ("Drive 5,000 m at night in total.", "மொத்தம் இரவில் 5,000 மீ ஓட்டுங்கள்.", "कुल मिलाकर रात में 5,000 मी चलाएँ।", "Conduce 5.000 m de noche en total.", "Dirija 5.000 m à noite no total.", "Melaju total 5.000 m di malam hari.", "Parcours 5 000 m de nuit au total."),
    ("Rush hour", "நெரிசல் நேரம்", "भीड़ का समय", "Hora punta", "Hora do rush", "Jam sibuk", "Heure de pointe"),
    # --- Retro Highway: in game ---------------------------------------------
    ("MISSION %d: %s", "பணி %d: %s", "मिशन %d: %s", "MISIÓN %d: %s", "MISSÃO %d: %s", "MISI %d: %s", "MISSION %d : %s"),
    ("REACH %d m!", "%d மீ அடையுங்கள்!", "%d मी तक पहुँचें!", "¡LLEGA A %d m!", "CHEGUE A %d m!", "CAPAI %d m!", "ATTEINS %d m !"),
    ("ONCOMING TRAFFIC ON THE LEFT!", "இடதுபுறம் எதிர் வாகனங்கள்!", "बाईं ओर सामने से ट्रैफ़िक!", "¡TRÁFICO EN CONTRA A LA IZQUIERDA!", "CONTRAMÃO À ESQUERDA!", "LALU LINTAS BERLAWANAN DI KIRI!", "CONTRESENS À GAUCHE !"),
    ("LOSE THE POLICE!", "காவலரிடமிருந்து தப்புங்கள்!", "पुलिस से बचो!", "¡DESPISTA A LA POLICÍA!", "DESPISTE A POLÍCIA!", "KABUR DARI POLISI!", "SÈME LA POLICE !"),
    ("SHIELD x%d", "கவசம் x%d", "ढाल x%d", "ESCUDO x%d", "ESCUDO x%d", "PERISAI x%d", "BOUCLIER x%d"),
    ("SHIELD SAVED YOU!", "கவசம் காப்பாற்றியது!", "ढाल ने बचा लिया!", "¡EL ESCUDO TE SALVÓ!", "O ESCUDO TE SALVOU!", "PERISAI MENYELAMATKANMU!", "LE BOUCLIER T'A SAUVÉ !"),
    ("CRASH  -%ds", "மோதல்  -%dவி", "टक्कर  -%dसे", "CHOQUE  -%ds", "BATIDA  -%ds", "TABRAKAN  -%ddtk", "ACCIDENT  -%ds"),
    ("CHECKPOINT  +%ds", "சோதனைச் சாவடி  +%dவி", "चेकपॉइंट  +%dसे", "CONTROL  +%ds", "POSTO DE CONTROLE  +%ds", "POS  +%ddtk", "CONTRÔLE  +%ds"),
    ("HEAD-ON MISS!", "நேருக்கு நேர் தப்பல்!", "आमने-सामने से बचे!", "¡ROCE DE FRENTE!", "RASPÃO DE FRENTE!", "NYARIS ADU MUKA!", "FRÔLEMENT DE FACE !"),
    ("NEAR MISS!", "மயிரிழை!", "बाल-बाल बचे!", "¡ROCE!", "RASPÃO!", "NYARIS!", "FRÔLEMENT !"),
    ("ONCOMING  x2", "எதிர்த்திசை  x2", "उल्टी दिशा  x2", "EN CONTRA  x2", "CONTRAMÃO  x2", "BERLAWANAN  x2", "CONTRESENS  x2"),
    ("  ·  NIGHT", "  ·  இரவு", "  ·  रात", "  ·  NOCHE", "  ·  NOITE", "  ·  MALAM", "  ·  NUIT"),
    ("City", "நகரம்", "शहर", "Ciudad", "Cidade", "Kota", "Ville"),
    ("Desert", "பாலைவனம்", "रेगिस्तान", "Desierto", "Deserto", "Gurun", "Désert"),
    ("Coast", "கடற்கரை", "तट", "Costa", "Litoral", "Pantai", "Côte"),
    ("Forest", "காடு", "जंगल", "Bosque", "Floresta", "Hutan", "Forêt"),
    ("Finish!", "முடிவுக் கோடு!", "फ़िनिश!", "¡Meta!", "Chegada!", "Finis!", "Arrivée !"),
    ("Time up!", "நேரம் முடிந்தது!", "समय खत्म!", "¡Se acabó el tiempo!", "Tempo esgotado!", "Waktu habis!", "Temps écoulé !"),
    ("Busted!", "பிடிபட்டீர்கள்!", "पकड़े गए!", "¡Te pillaron!", "Pego!", "Tertangkap!", "Arrêté !"),
    ("Crashed!", "மோதிவிட்டீர்கள்!", "टक्कर हो गई!", "¡Chocaste!", "Bateu!", "Tabrakan!", "Accident !"),
    ("Mission complete!", "பணி முடிந்தது!", "मिशन पूरा!", "¡Misión completada!", "Missão concluída!", "Misi selesai!", "Mission accomplie !"),
    ("Time left", "மீதமுள்ள நேரம்", "बचा समय", "Tiempo restante", "Tempo restante", "Sisa waktu", "Temps restant"),
    ("Finish bonus", "முடிவு போனஸ்", "फ़िनिश बोनस", "Bonus de llegada", "Bônus de chegada", "Bonus finis", "Bonus d'arrivée"),
    ("Short by", "குறைவு", "इतना कम", "Te faltaron", "Faltaram", "Kurang", "Il manquait"),
    ("Distance", "தூரம்", "दूरी", "Distancia", "Distância", "Jarak", "Distance"),
    ("Coins picked", "எடுத்த நாணயங்கள்", "उठाए सिक्के", "Monedas recogidas", "Moedas coletadas", "Koin diambil", "Pièces ramassées"),
    ("Oncoming lanes", "எதிர் பாதைகள்", "सामने वाली लेनें", "Carriles en contra", "Faixas na contramão", "Lajur berlawanan", "Voies à contresens"),
    ("Mission reward", "பணிப் பரிசு", "मिशन इनाम", "Premio de misión", "Prêmio da missão", "Hadiah misi", "Récompense de mission"),
    ("New vehicle", "புதிய வாகனம்", "नई गाड़ी", "Vehículo nuevo", "Veículo novo", "Kendaraan baru", "Nouveau véhicule"),
    ("Next mission", "அடுத்த பணி", "अगला मिशन", "Siguiente misión", "Próxima missão", "Misi berikutnya", "Mission suivante"),
    ("Mission", "பணி", "मिशन", "Misión", "Missão", "Misi", "Mission"),
    ("Mission %d", "பணி %d", "मिशन %d", "Misión %d", "Missão %d", "Misi %d", "Mission %d"),
    # --- Retro Highway: career screen and missions ---------------------------
    ("%d / %d missions complete", "%d / %d பணிகள் முடிந்தன", "%d / %d मिशन पूरे", "%d / %d misiones completadas", "%d / %d missões concluídas", "%d / %d misi selesai", "%d / %d missions accomplies"),
    ("Career complete! Replay any mission.", "தொழில் முடிந்தது! எந்தப் பணியையும் மீண்டும் விளையாடுங்கள்.", "करियर पूरा! कोई भी मिशन फिर खेलें।", "¡Carrera completada! Repite cualquier misión.", "Carreira concluída! Jogue qualquer missão de novo.", "Karier selesai! Mainkan ulang misi mana pun.", "Carrière terminée ! Rejoue n'importe quelle mission."),
    ("Next: %d. %s", "அடுத்தது: %d. %s", "अगला: %d. %s", "Siguiente: %d. %s", "Próxima: %d. %s", "Berikutnya: %d. %s", "Suivante : %d. %s"),
    ("Replay", "மீண்டும்", "फिर खेलें", "Repetir", "Repetir", "Ulangi", "Rejouer"),
    ("Clear mission %d first", "முதலில் பணி %d முடியுங்கள்", "पहले मिशन %d पूरा करें", "Supera antes la misión %d", "Conclua a missão %d primeiro", "Selesaikan misi %d dulu", "Réussis d'abord la mission %d"),
    ("First lap", "முதல் சுற்று", "पहला चक्कर", "Primera vuelta", "Primeira volta", "Putaran pertama", "Premier tour"),
    ("Drive 500 m", "500 மீ ஓட்டுங்கள்", "500 मी चलाएँ", "Conduce 500 m", "Dirija 500 m", "Melaju 500 m", "Parcours 500 m"),
    ("Loose change", "சில்லறை", "खुले पैसे", "Calderilla", "Trocados", "Uang receh", "Petite monnaie"),
    ("Pick up 10 coins in one run", "ஒரே ஓட்டத்தில் 10 நாணயங்களை எடுங்கள்", "एक दौड़ में 10 सिक्के उठाएँ", "Recoge 10 monedas en una partida", "Pegue 10 moedas em uma partida", "Ambil 10 koin dalam satu putaran", "Ramasse 10 pièces en une partie"),
    ("Close call", "நூலிழை", "बाल-बाल", "Por poco", "Quase", "Hampir saja", "Il s'en est fallu de peu"),
    ("Get 3 near misses", "3 மயிரிழை தப்பல்கள்", "3 बार बाल-बाल बचें", "Logra 3 roces", "Faça 3 raspões", "Dapatkan 3 nyaris tabrakan", "Réussis 3 frôlements"),
    ("Wrong side", "தவறான பக்கம்", "ग़लत तरफ़", "Lado equivocado", "Lado errado", "Sisi yang salah", "Mauvais côté"),
    ("Drive 150 m in the oncoming lanes", "எதிர் பாதைகளில் 150 மீ ஓட்டுங்கள்", "सामने वाली लेनों में 150 मी चलाएँ", "Conduce 150 m en carriles contrarios", "Dirija 150 m na contramão", "Melaju 150 m di lajur berlawanan", "Parcours 150 m à contresens"),
    ("Headlights on", "முகப்பு விளக்குகள் ஆன்", "हेडलाइट चालू", "Faros encendidos", "Faróis ligados", "Lampu depan menyala", "Phares allumés"),
    ("Drive 800 m at night", "இரவில் 800 மீ ஓட்டுங்கள்", "रात में 800 मी चलाएँ", "Conduce 800 m de noche", "Dirija 800 m à noite", "Melaju 800 m di malam hari", "Parcours 800 m de nuit"),
    ("Beat the clock", "கடிகாரத்தை வெல்லுங்கள்", "घड़ी को हराओ", "Gánale al reloj", "Vença o relógio", "Kalahkan waktu", "Bats le chrono"),
    ("Rookie getaway", "புதியவரின் தப்பிப்பு", "नौसिखिए का भागना", "Fuga de novato", "Fuga de novato", "Pelarian pemula", "Fuite de débutant"),
    ("Stay free for 800 m", "800 மீ பிடிபடாமல் இருங்கள்", "800 मी तक पकड़े न जाएँ", "Escapa durante 800 m", "Fuja por 800 m", "Bebas sejauh 800 m", "Reste libre 800 m"),
    ("City limits", "நகர எல்லை", "शहर की सीमा", "Límites de la ciudad", "Limites da cidade", "Batas kota", "Limites de la ville"),
    ("Drive 1,500 m", "1,500 மீ ஓட்டுங்கள்", "1,500 मी चलाएँ", "Conduce 1.500 m", "Dirija 1.500 m", "Melaju 1.500 m", "Parcours 1 500 m"),
    ("Head-on nerves", "நேருக்கு நேர் துணிவு", "आमने-सामने की हिम्मत", "Nervios de frente", "Nervos de frente", "Nyali adu muka", "Nerfs à contresens"),
    ("Get 5 near misses in Two-way", "இருவழியில் 5 மயிரிழை தப்பல்கள்", "दोतरफ़ा में 5 बार बाल-बाल बचें", "Logra 5 roces en Doble sentido", "Faça 5 raspões em Mão dupla", "Dapatkan 5 nyaris tabrakan di Dua arah", "Réussis 5 frôlements en Double sens"),
    ("Night shadows", "இரவு நிழல்கள்", "रात की परछाइयाँ", "Sombras nocturnas", "Sombras da noite", "Bayangan malam", "Ombres de la nuit"),
    ("Get 5 near misses at night", "இரவில் 5 மயிரிழை தப்பல்கள்", "रात में 5 बार बाल-बाल बचें", "Logra 5 roces de noche", "Faça 5 raspões à noite", "Dapatkan 5 nyaris tabrakan di malam hari", "Réussis 5 frôlements de nuit"),
    ("Coin run", "நாணய ஓட்டம்", "सिक्का दौड़", "Carrera de monedas", "Corrida das moedas", "Lari koin", "Course aux pièces"),
    ("Pick up 25 coins in one run", "ஒரே ஓட்டத்தில் 25 நாணயங்களை எடுங்கள்", "एक दौड़ में 25 सिक्के उठाएँ", "Recoge 25 monedas en una partida", "Pegue 25 moedas em uma partida", "Ambil 25 koin dalam satu putaran", "Ramasse 25 pièces en une partie"),
    ("Against the flow", "ஓட்டத்துக்கு எதிராக", "धारा के ख़िलाफ़", "Contra corriente", "Contra o fluxo", "Melawan arus", "À contre-courant"),
    ("Drive 400 m in the oncoming lanes", "எதிர் பாதைகளில் 400 மீ ஓட்டுங்கள்", "सामने वाली लेनों में 400 मी चलाएँ", "Conduce 400 m en carriles contrarios", "Dirija 400 m na contramão", "Melaju 400 m di lajur berlawanan", "Parcours 400 m à contresens"),
    ("Shake them off", "அவர்களை உதறுங்கள்", "उन्हें पीछे छोड़ो", "Sácatelos de encima", "Despiste-os", "Kabur dari mereka", "Sème-les"),
    ("Get 6 near misses with the police behind you", "காவல் பின்தொடரும்போது 6 மயிரிழை தப்பல்கள்", "पीछे पुलिस हो तब 6 बार बाल-बाल बचें", "Logra 6 roces con la policía detrás", "Faça 6 raspões com a polícia atrás", "Dapatkan 6 nyaris tabrakan saat dikejar polisi", "Réussis 6 frôlements avec la police aux trousses"),
    ("Spare seconds", "மிச்ச விநாடிகள்", "बचे सेकंड", "Segundos de sobra", "Segundos de sobra", "Detik tersisa", "Secondes en rab"),
    ("Finish a time trial with 10 s left", "10 வி மீதமிருக்க நேரப் போட்டியை முடியுங்கள்", "10 से बाकी रहते टाइम ट्रायल पूरा करें", "Termina una contrarreloj con 10 s de sobra", "Termine uma corrida contra o relógio com 10 s sobrando", "Selesaikan uji waktu dengan sisa 10 dtk", "Termine un contre-la-montre avec 10 s d'avance"),
    ("Night shift", "இரவுப் பணி", "रात की पाली", "Turno de noche", "Turno da noite", "Sif malam", "Équipe de nuit"),
    ("Drive 2,000 m at night", "இரவில் 2,000 மீ ஓட்டுங்கள்", "रात में 2,000 मी चलाएँ", "Conduce 2.000 m de noche", "Dirija 2.000 m à noite", "Melaju 2.000 m di malam hari", "Parcours 2 000 m de nuit"),
    ("Drive 3,000 m", "3,000 மீ ஓட்டுங்கள்", "3,000 मी चलाएँ", "Conduce 3.000 m", "Dirija 3.000 m", "Melaju 3.000 m", "Parcours 3 000 m"),
    ("Two-way traveller", "இருவழிப் பயணி", "दोतरफ़ा यात्री", "Viajero de doble sentido", "Viajante de mão dupla", "Pelancong dua arah", "Voyageur à double sens"),
    ("Drive 2,000 m in Two-way", "இருவழியில் 2,000 மீ ஓட்டுங்கள்", "दोतरफ़ा में 2,000 मी चलाएँ", "Conduce 2.000 m en Doble sentido", "Dirija 2.000 m em Mão dupla", "Melaju 2.000 m di Dua arah", "Parcours 2 000 m en Double sens"),
    ("Long chase", "நீண்ட துரத்தல்", "लंबा पीछा", "Persecución larga", "Perseguição longa", "Kejaran panjang", "Longue poursuite"),
    ("Stay free for 2,000 m", "2,000 மீ பிடிபடாமல் இருங்கள்", "2,000 मी तक पकड़े न जाएँ", "Escapa durante 2.000 m", "Fuja por 2.000 m", "Bebas sejauh 2.000 m", "Reste libre 2 000 m"),
    ("Thread the needle", "ஊசியில் நூல்", "सुई में धागा", "Enhebrar la aguja", "Passar a linha na agulha", "Memasukkan benang", "Enfiler l'aiguille"),
    ("Get 12 near misses", "12 மயிரிழை தப்பல்கள்", "12 बार बाल-बाल बचें", "Logra 12 roces", "Faça 12 raspões", "Dapatkan 12 nyaris tabrakan", "Réussis 12 frôlements"),
    ("Chicken run", "துணிச்சல் ஓட்டம்", "हिम्मत की दौड़", "Juego del gallina", "Racha de coragem", "Adu nyali", "Course de la peur"),
    ("Drive 800 m in the oncoming lanes", "எதிர் பாதைகளில் 800 மீ ஓட்டுங்கள்", "सामने वाली लेनों में 800 मी चलाएँ", "Conduce 800 m en carriles contrarios", "Dirija 800 m na contramão", "Melaju 800 m di lajur berlawanan", "Parcours 800 m à contresens"),
    ("Moonlight money", "நிலவொளி பணம்", "चाँदनी का पैसा", "Dinero a la luz de la luna", "Dinheiro ao luar", "Uang cahaya bulan", "Argent au clair de lune"),
    ("Pick up 30 coins at night", "இரவில் 30 நாணயங்களை எடுங்கள்", "रात में 30 सिक्के उठाएँ", "Recoge 30 monedas de noche", "Pegue 30 moedas à noite", "Ambil 30 koin di malam hari", "Ramasse 30 pièces de nuit"),
    ("Clock crusher", "கடிகார நொறுக்கி", "घड़ी तोड़", "Aplastarrelojes", "Esmaga-relógio", "Penghancur waktu", "Broyeur de chrono"),
    ("Finish a time trial with 20 s left", "20 வி மீதமிருக்க நேரப் போட்டியை முடியுங்கள்", "20 से बाकी रहते टाइम ट्रायल पूरा करें", "Termina una contrarreloj con 20 s de sobra", "Termine uma corrida contra o relógio com 20 s sobrando", "Selesaikan uji waktu dengan sisa 20 dtk", "Termine un contre-la-montre avec 20 s d'avance"),
    ("Untouchable", "தொட முடியாதவர்", "अछूता", "Intocable", "Intocável", "Tak tersentuh", "Intouchable"),
    ("Get 12 near misses with the police behind you", "காவல் பின்தொடரும்போது 12 மயிரிழை தப்பல்கள்", "पीछे पुलिस हो तब 12 बार बाल-बाल बचें", "Logra 12 roces con la policía detrás", "Faça 12 raspões com a polícia atrás", "Dapatkan 12 nyaris tabrakan saat dikejar polisi", "Réussis 12 frôlements avec la police aux trousses"),
    ("Cross country", "நாடு கடந்து", "देश पार", "Campo a través", "Cross-country", "Lintas negeri", "Tout terrain"),
    ("Drive 5,000 m", "5,000 மீ ஓட்டுங்கள்", "5,000 मी चलाएँ", "Conduce 5.000 m", "Dirija 5.000 m", "Melaju 5.000 m", "Parcours 5 000 m"),
    ("Daredevil", "துணிச்சல்காரர்", "जांबाज़", "Temerario", "Destemido", "Pemberani", "Casse-cou"),
    ("Get 15 near misses in Two-way", "இருவழியில் 15 மயிரிழை தப்பல்கள்", "दोतरफ़ा में 15 बार बाल-बाल बचें", "Logra 15 roces en Doble sentido", "Faça 15 raspões em Mão dupla", "Dapatkan 15 nyaris tabrakan di Dua arah", "Réussis 15 frôlements en Double sens"),
    ("Until dawn", "விடியும் வரை", "सुबह तक", "Hasta el amanecer", "Até o amanhecer", "Sampai fajar", "Jusqu'à l'aube"),
    ("Drive 4,000 m at night", "இரவில் 4,000 மீ ஓட்டுங்கள்", "रात में 4,000 मी चलाएँ", "Conduce 4.000 m de noche", "Dirija 4.000 m à noite", "Melaju 4.000 m di malam hari", "Parcours 4 000 m de nuit"),
    ("Wrong-way legend", "எதிர்த்திசை ஜாம்பவான்", "उल्टी दिशा का दिग्गज", "Leyenda en contramano", "Lenda da contramão", "Legenda arah berlawanan", "Légende du contresens"),
    ("Drive 1,500 m in the oncoming lanes", "எதிர் பாதைகளில் 1,500 மீ ஓட்டுங்கள்", "सामने वाली लेनों में 1,500 मी चलाएँ", "Conduce 1.500 m en carriles contrarios", "Dirija 1.500 m na contramão", "Melaju 1.500 m di lajur berlawanan", "Parcours 1 500 m à contresens"),
    ("Most wanted", "மிகவும் தேடப்படுபவர்", "मोस्ट वॉन्टेड", "El más buscado", "Mais procurado", "Paling dicari", "Ennemi public"),
    ("Stay free for 3,500 m", "3,500 மீ பிடிபடாமல் இருங்கள்", "3,500 मी तक पकड़े न जाएँ", "Escapa durante 3.500 m", "Fuja por 3.500 m", "Bebas sejauh 3.500 m", "Reste libre 3 500 m"),
    ("Time lord", "நேர அரசர்", "समय का स्वामी", "Señor del tiempo", "Senhor do tempo", "Penguasa waktu", "Maître du temps"),
    ("Finish a time trial with 30 s left", "30 வி மீதமிருக்க நேரப் போட்டியை முடியுங்கள்", "30 से बाकी रहते टाइम ट्रायल पूरा करें", "Termina una contrarreloj con 30 s de sobra", "Termine uma corrida contra o relógio com 30 s sobrando", "Selesaikan uji waktu dengan sisa 30 dtk", "Termine un contre-la-montre avec 30 s d'avance"),
    ("Highway king", "நெடுஞ்சாலை அரசர்", "हाईवे का राजा", "Rey de la carretera", "Rei da estrada", "Raja jalan raya", "Roi de l'autoroute"),
    ("Drive 8,000 m", "8,000 மீ ஓட்டுங்கள்", "8,000 मी चलाएँ", "Conduce 8.000 m", "Dirija 8.000 m", "Melaju 8.000 m", "Parcours 8 000 m"),
    # --- leaderboards, garage stats, game-over board lines, toasts, HUD ------
    ("Leaderboards", "லீடர்போர்டுகள்", "लीडरबोर्ड", "Clasificaciones", "Classificações", "Papan peringkat", "Classements"),
    ("Leaderboard", "லீடர்போர்டு", "लीडरबोर्ड", "Clasificación", "Classificação", "Papan peringkat", "Classement"),
    ("GO!", "போ!", "चलो!", "¡YA!", "JÁ!", "AYO!", "PARTEZ !"),
    ("MAX", "அதிகபட்சம்", "अधिकतम", "MÁX.", "MÁX.", "MAKS", "MAX"),
    ("Spd %d · Acc %d · Grip %d%s", "வேகம் %d · முடுக்கம் %d · பிடிப்பு %d%s", "गति %d · त्वरण %d · पकड़ %d%s", "Vel %d · Acel %d · Agarre %d%s", "Vel %d · Acel %d · Aderência %d%s", "Kcp %d · Akl %d · Cengkram %d%s", "Vit %d · Accél %d · Adhér %d%s"),
    (" · +%d shield", " · +%d கவசம்", " · +%d ढाल", " · +%d escudo", " · +%d escudo", " · +%d perisai", " · +%d bouclier"),
    ("Today", "இன்று", "आज", "Hoy", "Hoje", "Hari ini", "Aujourd'hui"),
    ("This week", "இந்த வாரம்", "इस सप्ताह", "Esta semana", "Esta semana", "Minggu ini", "Cette semaine"),
    ("All time", "எல்லா காலமும்", "सर्वकालिक", "Histórico", "Geral", "Sepanjang masa", "Depuis toujours"),
    ("Loading…", "ஏற்றுகிறது…", "लोड हो रहा है…", "Cargando…", "Carregando…", "Memuat…", "Chargement…"),
    ("Your best on this device", "இந்தச் சாதனத்தில் உங்கள் சிறந்தது", "इस डिवाइस पर आपका सर्वश्रेष्ठ", "Tu mejor marca en este dispositivo", "Seu melhor neste aparelho", "Terbaikmu di perangkat ini", "Ton record sur cet appareil"),
    ("No score for this period on this device yet.", "இந்தக் காலத்திற்கு இந்தச் சாதனத்தில் இன்னும் மதிப்பெண் இல்லை.", "इस अवधि के लिए इस डिवाइस पर अभी कोई स्कोर नहीं।", "Aún no hay puntuación de este periodo en este dispositivo.", "Ainda não há pontuação deste período neste aparelho.", "Belum ada skor untuk periode ini di perangkat ini.", "Pas encore de score pour cette période sur cet appareil."),
    ("Your rank %s", "உங்கள் தரம் · %s", "आपकी रैंक · %s", "Tu puesto · %s", "Sua posição · %s", "Peringkatmu · %s", "Ton rang · %s"),
    ("No scores %s yet. Play a round to set the first one!", "%s இன்னும் மதிப்பெண்கள் இல்லை. முதலாவதை அமைக்க ஒரு சுற்று விளையாடுங்கள்!", "%s अभी कोई स्कोर नहीं। पहला बनाने के लिए एक राउंड खेलें!", "Aún no hay puntuaciones (%s). ¡Juega una ronda y pon la primera!", "Ainda não há pontuações (%s). Jogue uma rodada e faça a primeira!", "Belum ada skor (%s). Main satu ronde untuk mencetak yang pertama!", "Pas encore de score (%s). Joue une partie pour signer le premier !"),
    ("Play a round to get on this board.", "இந்தப் பலகையில் இடம்பெற ஒரு சுற்று விளையாடுங்கள்.", "इस बोर्ड पर आने के लिए एक राउंड खेलें।", "Juega una ronda para entrar en esta tabla.", "Jogue uma rodada para entrar neste placar.", "Main satu ronde untuk masuk papan ini.", "Joue une partie pour entrer dans ce classement."),
    ("(you)", "(நீங்கள்)", "(आप)", "(tú)", "(você)", "(kamu)", "(toi)"),
    ("Every game's boards: %s", "எல்லா விளையாட்டுகளின் பலகைகள்: %s", "सभी गेम के बोर्ड: %s", "Tablas de todos los juegos: %s", "Placares de todos os jogos: %s", "Papan semua game: %s", "Classements de tous les jeux : %s"),
    ("No online boards for this game yet.", "இந்த விளையாட்டுக்கு இன்னும் ஆன்லைன் பலகைகள் இல்லை.", "इस गेम के लिए अभी कोई ऑनलाइन बोर्ड नहीं।", "Este juego aún no tiene tablas en línea.", "Este jogo ainda não tem placares online.", "Game ini belum punya papan online.", "Ce jeu n'a pas encore de classement en ligne."),
    ("Daily drive", "தினசரி ஓட்டம்", "दैनिक ड्राइव", "Conducción diaria", "Corrida diária", "Berkendara harian", "Course du jour"),
    ("Best score on today's road, stock car and no upgrades", "இன்றைய சாலையில் சிறந்த மதிப்பெண், அடிப்படைக் கார், மேம்பாடுகள் இல்லை", "आज की सड़क पर सर्वश्रेष्ठ स्कोर, साधारण कार और बिना अपग्रेड", "Mejor puntuación en la carretera de hoy, coche de serie y sin mejoras", "Melhor pontuação na estrada de hoje, carro de fábrica e sem melhorias", "Skor terbaik di jalan hari ini, mobil standar tanpa peningkatan", "Meilleur score sur la route du jour, voiture de série et sans amélioration"),
    ("This board opens soon. Your best on this device is below.", "இந்தப் பலகை விரைவில் திறக்கும். இந்தச் சாதனத்தில் உங்கள் சிறந்தது கீழே.", "यह बोर्ड जल्द खुलेगा। इस डिवाइस पर आपका सर्वश्रेष्ठ नीचे है।", "Esta tabla abrirá pronto. Abajo tienes tu mejor marca en este dispositivo.", "Este placar abre em breve. Seu melhor neste aparelho está abaixo.", "Papan ini segera dibuka. Skor terbaikmu di perangkat ini ada di bawah.", "Ce classement ouvre bientôt. Ton record sur cet appareil est ci-dessous."),
    ("Online boards are on the web version (%s). Your best on this device is below.", "ஆன்லைன் பலகைகள் இணையப் பதிப்பில் உள்ளன (%s). இந்தச் சாதனத்தில் உங்கள் சிறந்தது கீழே.", "ऑनलाइन बोर्ड वेब संस्करण पर हैं (%s)। इस डिवाइस पर आपका सर्वश्रेष्ठ नीचे है।", "Las tablas en línea están en la versión web (%s). Abajo tienes tu mejor marca en este dispositivo.", "Os placares online ficam na versão web (%s). Seu melhor neste aparelho está abaixo.", "Papan online ada di versi web (%s). Skor terbaikmu di perangkat ini ada di bawah.", "Les classements en ligne sont sur la version web (%s). Ton record sur cet appareil est ci-dessous."),
    ("You're offline, so this shows your best on this device. It will count once you're back online.", "நீங்கள் ஆஃப்லைனில் உள்ளீர்கள், எனவே இந்தச் சாதனத்தில் உங்கள் சிறந்தது காட்டப்படுகிறது. மீண்டும் இணைந்ததும் அது கணக்கில் சேரும்.", "आप ऑफ़लाइन हैं, इसलिए यह इस डिवाइस पर आपका सर्वश्रेष्ठ दिखा रहा है। वापस ऑनलाइन होते ही यह गिना जाएगा।", "No tienes conexión, así que se muestra tu mejor marca en este dispositivo. Contará cuando vuelvas a estar en línea.", "Você está offline, então aparece seu melhor neste aparelho. Ele vai contar quando você voltar a ficar online.", "Kamu sedang offline, jadi ini skor terbaikmu di perangkat ini. Skor akan dihitung saat kamu online lagi.", "Tu es hors ligne : voici ton record sur cet appareil. Il comptera dès ton retour en ligne."),
    ("NEW BEST!", "புதிய சாதனை!", "नया रिकॉर्ड!", "¡NUEVO RÉCORD!", "NOVO RECORDE!", "REKOR BARU!", "NOUVEAU RECORD !"),
    ("Couldn't reach the online boards. Your score will be sent next time.", "ஆன்லைன் பலகைகளை அடைய முடியவில்லை. உங்கள் மதிப்பெண் அடுத்த முறை அனுப்பப்படும்.", "ऑनलाइन बोर्ड तक नहीं पहुँच सके। आपका स्कोर अगली बार भेजा जाएगा।", "No se pudo conectar con las tablas en línea. Tu puntuación se enviará la próxima vez.", "Não foi possível acessar os placares online. Sua pontuação será enviada na próxima vez.", "Tidak bisa menjangkau papan online. Skormu akan dikirim lain kali.", "Impossible de joindre les classements en ligne. Ton score sera envoyé la prochaine fois."),
    ("Online boards are on the web version.", "ஆன்லைன் பலகைகள் இணையப் பதிப்பில் உள்ளன.", "ऑनलाइन बोर्ड वेब संस्करण पर हैं।", "Las tablas en línea están en la versión web.", "Os placares online ficam na versão web.", "Papan online ada di versi web.", "Les classements en ligne sont sur la version web."),
    ("Posting to the online board…", "ஆன்லைன் பலகைக்கு அனுப்புகிறது…", "ऑनलाइन बोर्ड पर भेजा जा रहा है…", "Enviando a la tabla en línea…", "Enviando para o placar online…", "Mengirim ke papan online…", "Envoi au classement en ligne…"),
    ("New online best!", "புதிய ஆன்லைன் சாதனை!", "नया ऑनलाइन रिकॉर्ड!", "¡Nuevo récord en línea!", "Novo recorde online!", "Rekor online baru!", "Nouveau record en ligne !"),
    ("Posted. Your online best still stands.", "அனுப்பப்பட்டது. உங்கள் ஆன்லைன் சாதனை அப்படியே உள்ளது.", "भेज दिया। आपका ऑनलाइन रिकॉर्ड कायम है।", "Enviado. Tu récord en línea sigue en pie.", "Enviado. Seu recorde online continua valendo.", "Terkirim. Rekor online-mu masih bertahan.", "Envoyé. Ton record en ligne tient toujours."),
    ("Your best is saved on this device.", "உங்கள் சிறந்தது இந்தச் சாதனத்தில் சேமிக்கப்பட்டது.", "आपका सर्वश्रेष्ठ इस डिवाइस पर सहेजा गया है।", "Tu mejor marca está guardada en este dispositivo.", "Seu melhor está salvo neste aparelho.", "Skor terbaikmu tersimpan di perangkat ini.", "Ton record est enregistré sur cet appareil."),
    ("Offline for now. Your score will be sent next time you're online.", "இப்போது ஆஃப்லைன். அடுத்த முறை இணையும்போது உங்கள் மதிப்பெண் அனுப்பப்படும்.", "अभी ऑफ़लाइन। अगली बार ऑनलाइन होने पर आपका स्कोर भेजा जाएगा।", "Sin conexión por ahora. Tu puntuación se enviará la próxima vez que te conectes.", "Offline por enquanto. Sua pontuação será enviada quando você ficar online.", "Sedang offline. Skormu akan dikirim saat kamu online lagi.", "Hors ligne pour l'instant. Ton score sera envoyé à ta prochaine connexion."),
    ("Achievement: %s", "சாதனை: %s", "उपलब्धि: %s", "Logro: %s", "Conquista: %s", "Pencapaian: %s", "Succès : %s"),
    ("Mission done: %s", "பணி முடிந்தது: %s", "मिशन पूरा: %s", "Misión cumplida: %s", "Missão cumprida: %s", "Misi selesai: %s", "Mission accomplie : %s"),
    # --- language picker ---------------------------------------------------
    ("Translations were machine-written and still need review by native speakers.",
     "மொழிபெயர்ப்புகள் இயந்திரத்தால் எழுதப்பட்டவை; தாய்மொழியாளர்களின் சரிபார்ப்பு இன்னும் தேவை.",
     "अनुवाद मशीन से लिखे गए हैं और अभी मूल भाषियों की जाँच बाकी है।",
     "Las traducciones son automáticas y aún deben revisarlas hablantes nativos.",
     "As traduções foram feitas por máquina e ainda precisam de revisão de falantes nativos.",
     "Terjemahan ditulis oleh mesin dan masih perlu ditinjau penutur asli.",
     "Les traductions sont automatiques et doivent encore être relues par des locuteurs natifs."),
]


def po_escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "i18n")
    os.makedirs(root, exist_ok=True)
    seen = set()
    for row in T:
        assert len(row) == 1 + len(LANGS), row[0]
        assert row[0] not in seen, "duplicate: " + row[0]
        seen.add(row[0])
    marker = re.compile(r"%[-0-9.]*[dsf%]")
    tables = {}
    for i, code in enumerate(LANGS):
        tables[code] = [row[1 + i] for row in T]
    for code in EXTRA:
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "i18n_highway", code + ".json"), encoding="utf-8") as f:
            d = json.load(f)
        missing = [row[0] for row in T if not d.get(row[0])]
        assert not missing, "%s is missing %d strings, e.g. %r" % (code, len(missing), missing[:3])
        tables[code] = [d[row[0]] for row in T]
    for code, vals in tables.items():
        for row, v in zip(T, vals):
            assert marker.findall(row[0]) == marker.findall(v), "%s: format markers differ in %r" % (code, row[0])
    for code in LANGS + EXTRA:
        lines = [
            "# Retro Highway and shared shell UI: %s." % code,
            "# MACHINE-WRITTEN translation: needs review by a native speaker.",
            "# Generated by tools/i18n_highway.py; edit the table there, not this file.",
            'msgid ""',
            'msgstr ""',
            '"Content-Type: text/plain; charset=UTF-8\\n"',
            '"Language: %s\\n"' % code,
            "",
        ]
        for row, v in zip(T, tables[code]):
            lines.append('msgid "%s"' % po_escape(row[0]))
            lines.append('msgstr "%s"' % po_escape(v))
            lines.append("")
        with open(os.path.join(root, code + ".po"), "w", encoding="utf-8") as f:
            f.write("\n".join(lines))
    print("wrote %d strings x %d languages" % (len(T), len(LANGS) + len(EXTRA)))


if __name__ == "__main__":
    main()
