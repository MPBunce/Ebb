//
//  AppCatalog+BundleIDs.swift
//  Ebb
//

import Foundation

extension AppCatalog {
    /// App Store bundle IDs, used to fetch each app's official icon.
    static let bundleIDs: [String: String] = [
        "Phone": "com.apple.mobilephone",
        "App Store": "com.apple.AppStore",
        "Camera": "com.apple.camera",
        "Clock": "com.apple.mobiletimer",
        "Calculator": "com.apple.calculator",
        "Settings": "com.apple.Preferences",
        "Messages": "com.apple.MobileSMS",
        "Mail": "com.apple.mobilemail",
        "Safari": "com.apple.mobilesafari",
        "Calendar": "com.apple.mobilecal",
        "Photos": "com.apple.mobileslideshow",
        "Maps": "com.apple.Maps",
        "Music": "com.apple.Music",
        "Notes": "com.apple.mobilenotes",
        "Reminders": "com.apple.reminders",
        "Weather": "com.apple.weather",
        "Wallet": "com.apple.Passbook",
        "Files": "com.apple.DocumentsApp",
        "Health": "com.apple.Health",
        "Podcasts": "com.apple.podcasts",
        "Books": "com.apple.iBooks",
        "Shortcuts": "com.apple.shortcuts",
        "Find My": "com.apple.findmy",
        "News": "com.apple.news",
        "Stocks": "com.apple.stocks",
        "Voice Memos": "com.apple.VoiceMemos",
        "Home": "com.apple.Home",
        "TestFlight": "com.apple.TestFlight",
        "FaceTime": "com.apple.facetime",
        "Contacts": "com.apple.MobileAddressBook",
        "Translate": "com.apple.Translate",
        "Fitness": "com.apple.Fitness",
        "WhatsApp": "net.whatsapp.WhatsApp",
        "Signal": "org.whispersystems.signal",
        "Telegram": "ph.telegra.Telegraph",
        "Messenger": "com.facebook.Messenger",
        "Discord": "com.hammerandchisel.discord",
        "Slack": "com.tinyspeck.chatlyio",
        "Microsoft Teams": "com.microsoft.skype.teams",
        "Zoom": "us.zoom.videomeetings",
        "Gmail": "com.google.Gmail",
        "Outlook": "com.microsoft.Office.Outlook",
        "Google Calendar": "com.google.calendar",
        "Google Drive": "com.google.Drive",
        "Notion": "notion.id",
        "Chrome": "com.google.chrome.ios",
        "Google": "com.google.GoogleMobile",
        "Google Docs": "com.google.Docs",
        "Google Sheets": "com.google.Sheets",
        "Brave": "com.brave.ios.browser",
        "Microsoft Word": "com.microsoft.Office.Word",
        "Microsoft Excel": "com.microsoft.Office.Excel",
        "PayPal": "com.yourcompany.PPClient",
        "Cash App": "com.squareup.cash",
        "Firefox": "org.mozilla.ios.Firefox",
        "Duolingo": "com.duolingo.DuolingoMobile",
        "Strava": "com.strava.stravaride",
        "Venmo": "net.kortina.labs.Venmo",
        "Spotify": "com.spotify.client",
        "YouTube Music": "com.google.ios.youtubemusic",
        "Shazam": "com.shazam.Shazam",
        "Twitch": "tv.twitch",
        "YouTube": "com.google.ios.youtube",
        "Netflix": "com.netflix.Netflix",
        "Audible": "com.audible.iphone",
        "Kindle": "com.amazon.Lassen",
        "Google Photos": "com.google.photos",
        "Google Maps": "com.google.Maps",
        "Waze": "com.waze.iphone",
        "Uber": "com.ubercab.UberClient",
        "Lyft": "com.zimride.instant",
        "Uber Eats": "com.ubercab.UberEats",
        "Airbnb": "com.airbnb.app",
        "Instagram": "com.burbn.instagram",
        "TikTok": "com.zhiliaoapp.musically",
        "X": "com.atebits.Tweetie2",
        "Threads": "com.burbn.barcelona",
        "Facebook": "com.facebook.Facebook",
        "Reddit": "com.reddit.Reddit",
        "Snapchat": "com.toyopagroup.picaboo",
        "LinkedIn": "com.linkedin.LinkedIn",
        "Pinterest": "pinterest",
    ]

    /// The App Store bundle ID for an app added from the catalog, if known.
    static func bundleID(forName name: String) -> String? { bundleIDs[name] }

    /// Launch links for more apps, keyed by App Store bundle ID. These can't be checked
    /// for being installed (iOS caps that at 50), but they open fine once added.
    static let extraSchemes: [String: String] = [
        "com.amazon.Amazon": "com.amazon.mobile.shopping://", // Amazon
        "com.evernote.iPhone.Evernote": "evernote://", // Evernote
        "com.todoist.ios": "todoist://", // Todoist
        "com.culturedcode.ThingsiPhone": "things:///", // Things 3
        "fm.overcast.overcast": "overcast://", // Overcast
        "au.com.shiftyjelly.podcasts": "pktc://", // Pocket Casts
        "net.shinyfrog.bear-iOS": "bear://", // Bear
        "com.agiletortoise.Drafts5": "drafts://", // Drafts
        "com.flexibits.fantastical2.iphone": "fantastical://", // Fantastical
        "md.obsidian": "obsidian://", // Obsidian
        "com.1password.1password": "onepassword://", // 1Password
        "com.fogcreek.trello": "trello://", // Trello
        "com.tumblr.tumblr": "tumblr://", // Tumblr
        "com.vimeo": "vimeo://", // Vimeo
        "com.soundcloud.TouchApp": "soundcloud://", // SoundCloud
        "doordash.DoorDashConsumer": "doordash://", // DoorDash
        "com.robinhood.release.Robinhood": "robinhood://", // Robinhood
        "com.calm.calmapp": "calm://", // Calm
        "com.getsomeheadspace.headspace": "headspace://", // Headspace
        "azdev.citymapper": "citymapper://", // Citymapper
        "com.samvermette.Transit": "transit://", // Transit
        "com.google.Translate": "googletranslate://", // Google Translate
        "com.microsoft.Office.Powerpoint": "ms-powerpoint://", // Microsoft PowerPoint
        "com.microsoft.onenote": "onenote://", // OneNote
        "com.viber": "viber://", // Viber
        "jp.naver.line": "line://", // LINE
        "com.tencent.xin": "weixin://", // WeChat
        "com.medium.reader": "medium://", // Medium
        "com.espn.ScoreCenter": "sportscenter://", // ESPN
        "com.hulu.plus": "hulu://", // Hulu
        "com.disney.disneyplus": "disneyplus://", // Disney+
        "com.amazon.aiv.AIVApp": "aiv://", // Prime Video
        "com.plexapp.plex": "plex://", // Plex
        "org.videolan.vlc-ios": "vlc://", // VLC
        "com.pandora": "pandora://", // Pandora
        "com.deezer.Deezer": "deezer://", // Deezer
        "com.aspiro.TIDAL": "tidal://", // TIDAL
        "com.asana.Asana": "asana://", // Asana
        "com.nytimes.NYTimes": "nytimes://", // The New York Times
        "com.yelp.yelpiphone": "yelp://", // Yelp
        "com.booking.BookingApp": "booking://", // Booking.com
        "com.cardify.tinder": "tinder://", // Tinder
        "com.google.Keep": "comgooglekeep://", // Google Keep
        "com.google.ios.youtubekids": "youtubekids://", // YouTube Kids
        "com.google.GoogleMeet": "gmeet://", // Google Meet
        "com.microsoft.skype.skype": "skype://", // Skype
        "com.grailr.CARROTweather": "carrotweather://", // CARROT Weather
        "com.etsy.etsyforios": "etsy://", // Etsy
        "com.ebay.iphone": "ebay://", // eBay
        "com.myfitnesspal.mfp": "mfp://", // MyFitnessPal
        "com.goodreads.Goodreads": "goodreads://", // Goodreads
        "com.hbo.hbonow": "hbomax://", // Max
        "com.crunchyroll.iphone": "crunchyroll://", // Crunchyroll
        "com.mojang.minecraftpe": "minecraft://", // Minecraft
    ]

    /// The launch link for an App Store app, if Ebb knows it.
    static func scheme(forBundleID bundleID: String) -> String? {
        if let name = bundleIDs.first(where: { $0.value == bundleID })?.key,
           let app = apps.first(where: { $0.name == name }) {
            return app.scheme
        }
        return extraSchemes[bundleID]
    }
}
