/// The vocabulary of `TaskFinder`, in English.
enum TaskWords {
    /// What people do after a meeting.
    static let verbs: Set = Set("""
        send resend share email mail call write draft prepare check review update fix schedule reschedule book create finish complete
        finalize confirm test deploy ship order buy pay sign submit upload add remove change move organize arrange invite introduce
        investigate document publish post forward ping remind collect gather compile analyze estimate design redesign build implement
        plan present train hire interview cancel renew negotiate approve circulate print report measure track compare contact reserve
        register install configure migrate merge refactor replace rewrite redo translate edit research validate verify clarify
        coordinate deliver launch announce assign escalate adjust revise correct clean convert export import calculate summarize
        outline sketch prototype ask inform notify reply respond invoice refund file handle own lead rename archive restore benchmark
        """.split(whereSeparator: \.isWhitespace).map(String.init))

    static let phrases = [
        "look into", "look at", "follow up", "get back to", "reach out", "put together", "take care of", "take a look", "find out",
        "figure out", "work on", "talk to", "talk with", "speak to", "speak with", "write up", "come up with", "set up", "sort out",
        "roll out", "hand over", "fill in", "fill out", "loop in", "touch base", "let you know", "let them know", "let him know",
        "let her know", "let everyone know", "make sure", "make a", "make the", "give you an update", "give them", "give you a call",
        "keep you posted", "keep you updated", "double check", "run the", "run a", "tell the", "tell them", "dig into", "sign up", "bring in",
    ]

    /// Too vague on their own, but a task together with a date: "I will have it on Monday".
    static let vagueVerbs: Set = ["do", "start", "have", "get", "bring", "take", "put", "make", "meet", "discuss", "read", "join", "visit", "decide", "give",
                                  "talk", "speak", "catch", "come"]

    static let days: Set = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "today", "tomorrow", "next", "this", "any"]

    /// Said during a call, about the call.
    static let smallTalk = [
        "share my screen", "share the screen", "share your screen", "share screen", "call it", "call that", "call this", "move on", "ask you", "add one thing",
        "add something", "add that", "make sense", "make a point", "make the point", "test my", "check in", "make a note", "be honest", "be back", "be brief", "be quick",
        "be there", "be out", "be away", "be off", "be on", "be in", "have a", "have time", "have to", "get it", "get that", "get there",
        "do that", "take a break", "take that",
    ]

    /// Words that start a sentence with a capital letter and are not a name.
    static let notNames: Set = [
        "i", "we", "you", "he", "she", "it", "they", "this", "that", "these", "those", "there", "here", "who", "what", "which", "how", "when", "where", "why",
        "nothing", "nobody", "something", "somebody", "someone", "everything", "everybody", "everyone", "anything", "anybody", "anyone",
        "all", "both", "some", "most", "many", "one", "each", "none", "people", "customers", "users", "things", "time", "today", "tomorrow",
        "the", "a", "an", "my", "our", "your", "his", "her", "their", "its", "if", "maybe", "hopefully", "as", "no", "yes", "please", "thanks",
        "sorry", "okay", "right", "sure", "well", "so", "and", "but", "then", "not", "hey", "hi", "hello", "everyone", "guys", "folks", "team",
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "next", "because", "also", "just", "actually", "exactly",
    ]
}
