//
//  CommonQuestions.swift
//  Ebb
//

import SwiftUI
import WidgetKit

struct CommonQuestion: Identifiable {
    let icon: String
    let question: String
    /// Markdown.
    let answer: String
    var id: String { question }

    static let all: [CommonQuestion] = [
        CommonQuestion(
            icon: "arrow.up.forward.app",
            question: "Why does iPhone ask to open an app the first time?",
            answer: "Widget taps go through Ebb, which then opens your app. iPhone asks once per app (\u{201C}Ebb wants to open…\u{201D}). Tap **Open** and it won't ask again for that app."
        ),
        CommonQuestion(
            icon: "magnifyingglass",
            question: "Why isn't one of my apps in Find apps?",
            answer: "iPhone only lets an app check for a limited list of other apps, so Ebb can detect about 60 popular ones. For anything else, search for it in **Add apps**. Results from the App Store are included. You can also add it by link or with a Shortcut, which can open any app."
        ),
        CommonQuestion(
            icon: "square.dashed",
            question: "I can see the edges of my widgets.",
            answer: "The widgets and wallpaper need the same color. Save Ebb's wallpaper from **Colors & wallpaper** and set it on your Home Screen. In light mode, use **Match widgets to my wallpaper** to fine-tune. If the wallpaper looks dimmed in dark mode, turn off **Dark Appearance Dims Wallpaper** in iPhone Settings › Wallpaper."
        ),
        CommonQuestion(
            icon: "square.grid.2x2",
            question: "How do I change which apps a widget shows?",
            answer: "Long-press the widget › **Edit Widget** › **App Widget**, and pick which of your app widgets it shows. Edit the apps themselves in Ebb under **Widgets**."
        ),
        CommonQuestion(
            icon: "rectangle.stack",
            question: "How do I hide my other apps?",
            answer: "Long-press the Home Screen, tap the page dots at the bottom, and uncheck the pages you don't want. Your apps stay in the App Library (swipe left past your last page), so nothing is deleted."
        ),
        CommonQuestion(
            icon: "clock",
            question: "Why is the clock widget sometimes a little behind?",
            answer: "iPhone decides when widgets redraw. Ebb gives the clock a new time every minute. Usually it's exact, but iPhone may pause updates briefly in Low Power Mode or while the screen is off."
        ),
        CommonQuestion(
            icon: "cloud.sun",
            question: "How does the Weather widget know where I am?",
            answer: "Turn on location in **Widgets › Weather widget** and choose **While Using the App or Widgets**. The widget then follows you. Otherwise it uses the last place Ebb saw. Your location is only sent to Apple Weather."
        ),
        CommonQuestion(
            icon: "hand.raised",
            question: "How does blocking work? Can Ebb see what I use?",
            answer: "Ebb uses Apple's Screen Time. You pick apps in Apple's own picker, and Ebb only gets private tokens, so it can block those apps without learning which ones they are."
        ),
        CommonQuestion(
            icon: "wind",
            question: "Why does the block screen send a notification?",
            answer: "iPhone doesn't let the block screen open apps. When you tap **Take a breath**, Ebb sends a notification. Tap it to start the breather, and the app unlocks for a while afterwards."
        ),
        CommonQuestion(
            icon: "leaf",
            question: "How is Time Saved counted?",
            answer: "iPhone doesn't share real Screen Time totals with apps, so it's an estimate. Each time Ebb stops an app and you don't open it (at a mindful pause, a breather, or the block screen), it counts a typical visit: YouTube 7 min, TikTok 6, Facebook 4, Instagram 3, X and Pinterest 2, based on average session lengths. Other apps use the setting in **Widgets**, 3 minutes by default."
        ),
        CommonQuestion(
            icon: "hourglass",
            question: "Where do the Life widget's numbers come from?",
            answer: "US life expectancy averages from the CDC (2023), based on the birthday and sex you enter in **Widgets**. They're averages, not predictions, and if you outlive one the widget counts your extra time with a +."
        ),
        CommonQuestion(
            icon: "sparkles",
            question: "What's in Ebb Plus?",
            answer: "A one-time purchase, not a subscription. It adds up to \(EbbPlus.plusAppWidgets) app widgets (\(EbbPlus.freeAppWidgets) are free), extra clock styles, the large Time & Life widget for the Today View, unlimited habits (\(EbbPlus.freeHabits) are free), and To-Do with its widget. Everything else is free."
        ),
        CommonQuestion(
            icon: "square.grid.2x2",
            question: "What can each widget show?",
            answer: "Apps and Spacer come in medium and large; the rest also come in small. Long-press one › Edit Widget for its options.\n\n**Clock**: style and date.\n**Year**: today, this week, month, or year, as a percent, bar, dots, ring, or countdown.\n**Life**: years, weeks & days, percent, bar, years as dots, ring, or weeks left, lived or remaining.\n**Time Saved**: a number, a breakdown, or what it adds up to.\n**Weather**: now, the next hours, or the week, in °C or °F. For a widget that follows you, allow location **While Using the App or Widgets**.\n**Habits** and **To-Do**: tick things off right from the Home Screen.\n**Spacer**: an empty block for spacing things out."
        ),
        CommonQuestion(
            icon: "checklist",
            question: "How do I build a habit that sticks?",
            answer: "Make it small and tie it to something you already do. In a habit's **Edit**, fill in **After** (\u{201C}I pour my coffee\u{201D}) and **At least** (\u{201C}read one page\u{201D}): on hard days the tiny version still counts. **Never miss twice** keeps one missed day a week from breaking your streak. Habits can run on chosen days or a few times a week, count up (8 glasses), and remind you only if they're not done yet. Automatic habits tick themselves off from your focus sessions, the apps you resist, and your daily limit."
        ),
        CommonQuestion(
            icon: "lock.shield",
            question: "What data does Ebb collect?",
            answer: "None. Your apps, settings, age, and history stay on this iPhone. Ebb only goes online to fetch app icons from the App Store and, if you use the Weather widget, the forecast from Apple Weather."
        ),
    ]
}
