import Foundation

/// A week of meetings that never happened.
enum DemoWeek {
    static let meetings = [kickoff, designReview, planning, interview, budget, printShop]

    private static let kickoff = DemoMeeting(
        title: "Pilot kickoff with Northwind", daysAgo: 0, hour: 9, minute: 30,
        ownNotes: "Morning dispatch takes two people three hours. This is what they want to get rid of.\nThey liked the driver view a lot.",
        transcript: """
            others 0:04 Good morning! Can you hear us?
            you 0:07 Loud and clear. Thanks for making time, I know it is a busy week for you.
            others 0:13 Of course. Our operations lead is here with me, because she will run the pilot on our side.
            you 0:21 Perfect. I would like to leave this call with three things: the scope, the dates, and what a good result looks like.
            others 0:33 That works. The biggest pain is the morning dispatch. It takes two people about three hours, every single day.
            you 0:45 Is that mostly phone calls?
            others 0:48 Phone calls, and a spreadsheet that only one person really understands. When she is on vacation, we are in trouble.
            you 1:02 With the pilot, dispatch happens on one screen, and every driver sees the stops on a phone. Here, this is the driver view.
            others 1:18 Oh, that is nice. The big button for a delivered stop is exactly what they need. They wear gloves half the year.
            you 1:31 How many trucks would you start with?
            others 1:34 Twelve, all from the Oakland warehouse. The refrigerated loads are more complicated, they need temperature records.
            you 1:48 Then let's go with Oakland only, and leave the refrigerated loads for later.
            others 1:56 Agreed. That keeps it simple.
            you 2:00 For the dates, what about starting on March third and running it for four weeks?
            others 2:09 March third works for us. The quarter ends on March thirty-first, so we would have a result just in time.
            you 2:21 And what would make you say yes at the end?
            others 2:26 If dispatch takes less than one hour instead of three, and the drivers do not call in all the time. Say half the calls.
            you 2:39 So under one hour for dispatch, and half the calls. We can measure both, your phone system has the numbers.
            others 2:51 Yes, I can get those numbers. I will send you the call report for January by Thursday.
            you 3:01 Great. We need the stop list too, so that we can import it before the training.
            others 3:09 I can send that as well. It is a big file, is that a problem?
            you 3:14 Not at all. I will send you a link for the upload this afternoon.
            others 3:21 What does the training look like? Our drivers start at five in the morning, so they do not have much time.
            you 3:30 Half an hour, in two groups, right at the warehouse. I will come over on February twenty-sixth.
            others 3:41 That would be great. Can you bring a printed page they can keep in the truck?
            you 3:48 Yes, I will bring printed guides for all twelve drivers.
            others 3:54 One more thing. Who do we call when something breaks at five in the morning?
            you 4:02 Good question. We have support from six, so I have to find out what we can do for that first hour.
            others 4:12 Please do. That will be the first thing the drivers ask.
            you 4:17 I will. Now the price. The pilot is free, and after that it is eighteen dollars per truck and month.
            others 4:28 For all forty trucks that would be seven hundred and twenty dollars a month. That is within what we planned.
            you 4:39 Exactly. And there is no minimum term.
            others 4:43 Good. Who signs off on our side is still open, because the budget owner changes in April.
            you 4:52 Would it help if I put the numbers on one page for that person?
            others 4:57 That would help a lot, yes.
            you 5:00 Then I will write a one-page summary before the pilot ends.
            others 5:06 Perfect. So we start on March third with twelve trucks from Oakland.
            you 5:13 That is the plan. Thank you both, this was a really good start.
            others 5:18 Thank you. Talk to you soon!
            """,
        draft: NotesDraft(
            title: "Pilot kickoff with Northwind",
            summary: [
                "Northwind wants to get rid of its morning dispatch by phone and spreadsheet, which takes two people about three hours every day.",
                "The pilot covers twelve trucks from the Oakland warehouse and runs for four weeks from March 3. It counts as a success when dispatch takes less than one hour and drivers call in half as often. After the free pilot the price is $18 per truck and month, which is within their plan for all forty trucks.",
            ],
            decisions: ["Oakland only, twelve trucks, refrigerated loads later", "Start on March 3 and run for four weeks", "Success means dispatch under one hour and half the calls"],
            actions: [
                Todo(text: "Send Northwind a link to upload the stop list", owner: "You", due: "this afternoon", isDone: true),
                Todo(text: "Send the call report for January", owner: "Northwind", due: "Thursday"),
                Todo(text: "Train the drivers at the warehouse, bring printed guides", owner: "You", due: "February 26"),
                Todo(text: "Find out who helps when something breaks at five in the morning", owner: "You"),
                Todo(text: "Write a one-page summary for the new budget owner", owner: "You", due: "end of pilot"),
            ],
            questions: ["Who signs off at Northwind when the budget owner changes in April?"]
        ),
        notes: .model,
        answers: [
            Answer(question: "What has to happen before the training?",
                   text: "Northwind sends the stop list, so that it can be imported before the training on February 26. You promised them a link for the upload, because the file is big.",
                   times: [181, 194, 210], writer: .appleIntelligence),
        ],
        replies: [
            "What did I promise?": "A link to upload the stop list this afternoon [3:14], the training at the warehouse on February 26 [3:30] with printed guides for all twelve drivers [3:48], an answer about help at five in the morning [4:02], and a one-page summary before the pilot ends [5:00].",
            "What is still open?": "Who signs off at Northwind, because the budget owner changes in April [4:43]. And who the drivers can call when something breaks before six in the morning [3:54].",
            "Write a follow-up message": "Hi both, thank you for the good start today. We begin on March 3 with twelve trucks from Oakland and run for four weeks [5:06]. I will send you the link for the stop list this afternoon [3:14]. Could you send me the call report for January by Thursday [2:51]? The training is on February 26, right at your warehouse [3:30]. See you there!",
        ]
    )

    private static let designReview = DemoMeeting(
        title: "Design review", daysAgo: 1, hour: 14,
        ownNotes: "Empty screen needs one clear button, not three.",
        transcript: """
            you 0:03 All right, let me share the new start screen. I will go through it once and then we talk.
            others 0:12 Go ahead.
            you 0:15 This is what someone sees after signing up. There are three buttons now: import, connect and start from scratch.
            others 0:27 I would be lost there. Three choices, and I do not know yet what any of them means.
            you 0:35 Fair. We could show only the import, and put the other two behind a small link.
            others 0:44 Yes. In the last test, seven out of nine people started with the import anyway.
            you 0:53 Good point, I forgot about that test. Then we decided: one button, import first.
            others 1:01 Can you make the button say what happens? Something like, bring in your stops.
            you 1:09 I like that. I will change the text and send you a new version tomorrow.
            others 1:17 The colors are much better, by the way. But the grey text under the title is hard to read outside.
            you 1:27 You mean in sunlight?
            others 1:29 Yes, on the loading dock. Everybody there turns the brightness all the way up.
            you 1:36 Then I will make it darker, and we test it on a phone outside.
            others 1:43 I can do that test on Friday, I am at the warehouse anyway.
            you 1:50 That would be perfect. What about the map, do we keep it on the first screen?
            others 1:57 I am not sure. It looks good, but it takes four seconds to load on a slow connection.
            you 2:06 Let me measure that properly before we decide.
            others 2:11 Okay. Then we talk about the map next week.
            """,
        draft: NotesDraft(
            title: "Design review",
            summary: ["The new start screen gets one clear button instead of three, because most people begin with the import. Text has to be readable outside, on the loading dock."],
            decisions: ["One button on the start screen, import first", "The map is decided next week, after measuring how long it takes to load"],
            actions: [
                Todo(text: "Change the text of the button and send a new version", owner: "You", due: "tomorrow"),
                Todo(text: "Make the grey text under the title darker", owner: "You"),
                Todo(text: "Test the screen on a phone outside", owner: "Others", due: "Friday"),
                Todo(text: "Measure how long the map takes on a slow connection", owner: "You"),
            ],
            questions: ["Does the map stay on the first screen?"]
        ),
        notes: .model
    )

    private static let planning = DemoMeeting(
        title: "Weekly planning", daysAgo: 2, hour: 9,
        transcript: """
            others 0:02 Morning. Let's keep it short today, I have to leave at half past.
            you 0:08 Sure. Three topics: the release, the new hire, and the trade fair in April.
            others 0:16 The release first. Where are we?
            you 0:19 Eleven of fourteen tasks are done. The last three are the import, the help pages and the crash on old phones.
            others 0:31 Is the crash a big one?
            you 0:33 It hits about two percent of people, all of them on phones from 2019. I will fix it by Wednesday.
            others 0:44 Good. Then we agreed to release on Thursday, not on Friday. I do not want to spend another weekend on support.
            you 0:54 Thursday is fine with me.
            others 0:56 The new hire starts on Monday. Can you prepare the laptop and the accounts?
            you 1:04 Yes, I will do that on Friday morning.
            others 1:09 And the trade fair. The booth costs 3,400 dollars, and we have to tell them by the end of the month.
            you 1:19 Last year we got around sixty contacts there. Nine of them became customers.
            others 1:27 That is not bad at all. Let's do it again, then.
            you 1:32 Agreed. Who is going to be at the booth?
            others 1:36 Let me check my calendar first.
            you 1:39 No problem. I will ask the organizers for a corner spot this time.
            others 1:46 Great. Then have a good week, everybody.
            """,
        notes: .highlights
    )

    private static let interview = DemoMeeting(
        title: "Interview with a warehouse lead", daysAgo: 3, hour: 11,
        transcript: """
            you 0:03 Thanks for taking the time. I would like to understand how your morning works, from the first truck to the last.
            others 0:13 Happy to help. I get in at half past four. The first trucks leave at five fifteen, so there is not much room.
            you 0:24 What do you do in those forty-five minutes?
            others 0:28 Mostly I look for mistakes. A stop on the wrong route, a door code that is missing, that kind of thing.
            you 0:39 How often does that happen?
            others 0:41 Every day. Three or four stops out of two hundred. It does not sound like much, but every one of them costs twenty minutes.
            you 0:54 What would help you the most?
            others 0:57 If I could see the ones that look strange before I print the lists. Then I would have time to call someone.
            you 1:08 So a list of stops that need a second look.
            others 1:12 Exactly. And please, no more passwords. I have eleven of them on a piece of paper.
            you 1:20 That is good to know. Can I come by one morning and watch?
            others 1:26 Sure, but you have to be there at half past four.
            you 1:31 I will be there. Would next Tuesday work?
            others 1:35 Tuesday is fine. I will tell them at the gate.
            """,
        draft: NotesDraft(
            title: "Interview with a warehouse lead",
            summary: ["The warehouse lead has forty-five minutes before the first truck leaves and spends most of it looking for mistakes in the routes. Three or four stops out of two hundred are wrong every day, and each one costs about twenty minutes."],
            decisions: ["Visit the warehouse next Tuesday at half past four"],
            actions: [Todo(text: "Go to the warehouse and watch a morning", owner: "You", due: "Tuesday"), Todo(text: "Tell the gate about the visit", owner: "Others")],
            questions: []
        )
    )

    private static let budget = DemoMeeting(
        title: "Budget check", daysAgo: 5, hour: 16,
        transcript: """
            others 0:02 I have the numbers for November in front of me. We spent 18,200 dollars, about six percent less than planned.
            you 0:12 That is good news. Where does the difference come from?
            others 0:16 Mostly travel. Two trips were moved to January.
            you 0:21 So it is not saved, only later.
            others 0:24 Right. For next year I need your numbers for software by December fifteenth.
            you 0:32 I will send them on Monday. I want to cancel two tools that nobody uses any more.
            others 0:40 How much would that save?
            you 0:42 About 140 dollars a month.
            others 0:46 Every bit helps. Can you also check if we still need the second phone line?
            you 0:52 Yes, I will ask around this week.
            """,
        notes: .highlights
    )

    private static let printShop = DemoMeeting(
        title: "Call with the print shop", daysAgo: 6, hour: 10, minute: 15,
        ownNotes: "Ask for matte paper. Glossy pages cannot be read in the cab.",
        transcript: """
            you 0:02 Hi, I am calling about printed guides, folded to a small size, about two hundred of them.
            others 0:10 Sure. Which paper would you like?
            you 0:13 Something matte that survives a truck, please.
            others 0:17 Then I would take the heavy one. For two hundred copies that is 164 dollars, ready in four days.
            you 0:26 That sounds good. I will send you the file tomorrow.
            others 0:31 Perfect. You will get a proof before we print.
            """
    )
}
