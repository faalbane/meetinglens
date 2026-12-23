# Mac App Store listing: MeetingLens

| Field | Text |
| --- | --- |
| Name | MeetingLens: AI Meeting Notes |
| Subtitle | On-device transcripts, no bot |
| Category | Productivity (second: Business) |
| Price | Free, with one in-app purchase |
| Age rating | 4+, every answer is "None" or "No" |
| Bundle ID | co.nextuptechnologies.meetinglens.appstore |
| Privacy policy URL | https://nextuptechnologies.co/app-privacy#meetinglens |
| Support URL | https://nextuptechnologies.co/app-support#meetinglens |
| Marketing URL | leave empty: the page about the Mac apps shows prices |
| Copyright | 2026 NextUp Technologies LLC |
| App Privacy | Data Not Collected (we get nothing; a person can connect an AI service of their own) |
| Encryption | None beyond what macOS provides (`ITSAppUsesNonExemptEncryption` is NO) |

**In-app purchase**

| Field | Text |
| --- | --- |
| Type | Non-Consumable |
| Reference name | MeetingLens Pro |
| Product ID | co.nextuptechnologies.meetinglens.pro |
| Price | $49.00 |
| Display name | MeetingLens Pro |
| Description | AI notes and answers for every meeting |
| Family Sharing | Off (it cannot be turned off again later) |
| Review picture | `screenshots/meetinglens-purchase-store.png` |
| Review notes | Click "Make notes" under a transcript. After three meetings this window appears. It is also in Settings, under MeetingLens Pro, with "Restore Purchases". |

**Keywords** (no names of other companies: guideline 2.3.7)

    transcribe,transcription,private,offline,minutes,summary,call,speech,voice,text,taker,live,interview

**Promotional text**

    Join your call as always. MeetingLens writes down both sides on your Mac and turns them into notes: what was decided, who does what, and what is still open.

**Description**

    Notes for your meetings, made on your Mac.

    MeetingLens writes down what you say and what the others say, in any app: a video call, a phone call on your Mac, a web page. No bot joins the call. Afterwards it turns the transcript into notes with decisions, tasks and open questions.

    HOW IT WORKS
    - Join your call as always and press Start
    - Type what matters to you while the transcript runs along
    - Press Stop, and the transcript is there
    - Press Make notes, or ask a question about the meeting. Every answer shows the moments it is based on

    THE SOUND NEVER LEAVES YOUR MAC
    Your Mac turns speech into text by itself. The sound is never saved and never sent. There is no account, and we get nothing from your meetings.

    WHO WRITES THE NOTES
    - Highlights: simple rules that pick decisions, promises, questions and numbers, and quote them
    - Apple Intelligence, on your Mac. It has to be turned on in System Settings
    - An AI service of your own, if you connect one. Then it gets the text of the meetings you ask about. MeetingLens asks for your permission first

    FREE
    - Transcripts of every meeting, of any length
    - Highlights, your own notes, search, copy and export
    - AI notes and answers for your first 3 meetings

    MEETINGLENS PRO (IN-APP PURCHASE)
    - AI notes and answers for every meeting
    - A copy of every meeting in a folder you choose, as Markdown
    - Pay once. No subscription

    GOOD TO KNOW
    - Needs a Mac with Apple silicon
    - macOS downloads the speech model for your language once
    - Transcripts and notes can contain mistakes. Check what matters
    - Tell the others that you are taking notes this way. In some places everyone has to agree first

**What's New**

    The first version in the Mac App Store.

**Notes for App Review**

    WHAT IT IS
    MeetingLens takes notes in meetings. It listens to the microphone (the person) and to the sound of the Mac (the other people, through a Core Audio process tap). Apple's Speech framework turns both into text on the Mac. No sound is saved or sent.

    HOW TO TRY IT
    1. Open the app and press Continue. macOS asks for the microphone, then for system audio recording. Please allow both.
    2. Play a video with speech in any app, press Start and confirm that the people in the call know about it. Say a few sentences. The first time, macOS downloads the speech model for your language.
    3. Press Stop, then Make notes. "Highlights" works on every Mac. Apple Intelligence has to be turned on in System Settings.

    While it records, the window shows the time and the running transcript, the menu bar icon changes, and macOS shows its own sign.

    WITHOUT A MEETING
    Started in Terminal with
        open -a MeetingLens --args --demo
    the app shows made-up meetings, asks for no permission and saves nothing. It is meant for you and for our pictures, and unlocks nothing.

    THE PURCHASE
    "MeetingLens Pro" (co.nextuptechnologies.meetinglens.pro) is in Settings under MeetingLens Pro, with Restore Purchases. It is also offered on Make notes once three meetings have used AI notes.

    A PERSON'S OWN AI SERVICE
    In Settings, a person can enter the address and the key of an AI service they already use. The app sends nothing to it before they allow it in a window that names the service and says what is sent (guideline 5.1.2). There is no such question for a model that runs on the person's own Mac or network. We neither offer nor sell such a service, and the app is complete without one.

    A LINK FROM ANOTHER APP
    Our app Meeting Reminder can open MeetingLens with the title of a meeting that is about to start (meetinglens://). It only fills in the title. A recording starts when the person presses Start.

    PRIVACY
    No account, no analytics, no server of ours.
