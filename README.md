# תרגום עברי לבלאטרו / Hebrew Translation for Balatro

תרגום מלא של המשחק Balatro לעברית עם תמיכה מלאה בכתיבה מימין לשמאל (RTL) ופונט פיקסל עברי.

Full Hebrew (RTL) translation for Balatro with a custom Hebrew pixel font.

---

## התקנה / Installation

### Balatro Mod Manager (מומלץ / recommended)

1. פתח את [Balatro Mod Manager](https://github.com/skyline69/balatro-mod-manager), חפש `Hebrew` והתקן. המוד צריך את Steamodded ואת Lovely: אם הם חסרים, התקן גם אותם משם.
2. הפעל את המשחק. העברית נדלקת לבד, בלי הגדרות.

---

1. Open [Balatro Mod Manager](https://github.com/skyline69/balatro-mod-manager), search for `Hebrew` and install. The mod needs Steamodded and Lovely: if they are missing, install them there too.
2. Launch the game. Hebrew turns on by itself; there is nothing to set.

### ידנית / Manual

1. התקן [Steamodded](https://github.com/Steamodded/smods/releases) (1.0.0 BETA ומעלה / or later) ו-[Lovely Injector](https://github.com/ethangreen-dev/lovely-injector/releases)
2. חלץ את התיקייה `HebrewBalatro` מתוך ה-zip אל / extract the `HebrewBalatro` folder from the zip to:
   - Windows: `%AppData%\Balatro\Mods\`

### חזרה לאנגלית / Back to English

כבה או מחק את המוד. Disable or remove the mod.

## תכונות / Features

- תרגום מלא של כל הטקסט במשחק
- כתיבה מימין לשמאל (RTL): סוגריים, מספרים וסימני פיסוק במקום הנכון בכל מסך
- פונט פיקסל עברי המשתלב עם הסגנון של Balatro
- ₪ במקום $

## פיתוח / Development

- `bidi.lua` מסדר טקסט עברי לפי Unicode BiDi (UAX #9). בדיקה / test: `luajit tests/bidi_test.lua`
- בניית ה-zip לפרסום / build the release zip: `git archive --prefix=HebrewBalatro/ -o HebrewBalatro-<version>.zip HEAD`

## קרדיטים / Credits

- תרגום: Hen Hatuka
- פונט: IBM VGA Hebrew + m6x11plus (merged)
