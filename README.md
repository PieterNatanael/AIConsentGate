# AIConsentGate

Ask before your iOS app sends user data to a third-party AI, and make sure it never sends anything without a yes.

AIConsentGate is a small Swift package for SwiftUI apps. It shows a clear consent screen that names the AI provider, remembers the answer, and blocks every gated AI call until the user agrees. Users can review and withdraw their consent in Settings. If they say no, an optional add-on can run the feature on Apple's on-device model instead.

It doesn't talk to any AI service itself: your app keeps its own AI client, and the kit only decides whether a call may run. No networking, no analytics, no tracking.

<p>
  <img src="docs/images/consent-sheet.png" width="230" alt="Consent screen asking to allow sending data to Anthropic (Claude), listing what is sent and what is not sent, with Not now and Allow buttons">
  <img src="docs/images/answer-cloud.png" width="230" alt="Demo app showing a summary labeled Answered by Anthropic (Claude)">
  <img src="docs/images/settings.png" width="230" alt="Settings screen listing Anthropic (Claude) as Allowed, with a Consent history row">
</p>

## The problem

In November 2025 Apple updated [App Review Guideline 5.1.2(i)](https://developer.apple.com/app-store/review/guidelines/#data-use-and-sharing) to name AI explicitly:

> "You must clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so."

Apps that send user text, photos or other personal data to a service such as Claude, ChatGPT or Gemini without a clear disclosure and an explicit opt-in are being rejected under 5.1.1(i) and 5.1.2(i). A line in the privacy policy isn't enough: the user has to agree in the app, before the first request.

## Features

- **Consent screen** that leads with the provider's name ("Anthropic (Claude)"), says why data is sent, lists what is sent and what is not, and links both privacy policies. Allow and Not now have equal weight, and nothing is pre-selected.
- **A gate** around every AI call: `requireConsent(for:)` runs your code only after a yes, and asks the user if they haven't answered yet.
- **Versioned consent.** When you change what your feature sends, raise the disclosure's version, and users who agreed to the old one are asked again.
- **Swiping the sheet away is not a no.** The call is cancelled and nothing is recorded, so the user is asked again next time.
- **Settings section** to review and withdraw consent per provider.
- **Optional local consent history** (what was agreed, which version, when), with JSON export. It stays on the device.
- **Optional on-device fallback** with Apple's Foundation Models framework (iOS, macOS and visionOS 26+), with a user-facing reason when it isn't available.
- **Translated into 11 languages** (English, Indonesian, Spanish, French, German, Brazilian Portuguese, Japanese, Korean, Simplified Chinese, Italian and Dutch), VoiceOver labels and hints, Dynamic Type up to the largest accessibility sizes, light and dark mode, iPhone, iPad, Mac and Vision Pro.

## Requirements

- iOS 17, macOS 14 or visionOS 1 and later. The on-device fallback works on iOS, macOS and visionOS 26 and later; on older systems it reports itself as unavailable.
- Swift 6 / Xcode 16 or later.

## Installation

In Xcode, choose **File › Add Package Dependencies…** and enter:

```
https://github.com/PieterNatanael/AIConsentGate
```

Or add it to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/PieterNatanael/AIConsentGate", from: "1.2.0"),
],
targets: [
    .target(name: "MyApp", dependencies: [
        "AIConsentGate",
        "AIConsentGateOnDevice", // optional
    ]),
]
```

## Quick start

```swift
let consent = AIConsentManager(disclosures: [
    AIDataDisclosure(provider: .anthropic, version: 1, purpose: "To summarize the text you select.",
                     dataSent: ["The text you select"], appPrivacyPolicyURL: privacyPolicyURL)
])
ContentView().environment(consent).aiConsentPresenter(consent)   // shows the sheet when needed
let summary = try await consent.requireConsent(for: .anthropic) { try await claude.summarize(text) }
```

Keep one `AIConsentManager` for the whole app (for example in `@State` on your `App`), and attach `.aiConsentPresenter(_:)` once, near the root.

## Usage

### Describe what you send

Write the disclosure for what your feature really sends. Reviewers read it, and so do users.

```swift
extension AIDataDisclosure {
    static let summaries = AIDataDisclosure(
        provider: .anthropic,
        version: 1,
        purpose: "To summarize the text you select.",
        dataSent: ["The text you select"],
        dataNotSent: ["Your name, email or account", "Anything else on this device"],
        appPrivacyPolicyURL: URL(string: "https://example.com/privacy")!
    )
}
```

`.anthropic`, `.openAI` and `.google` are built in. For another provider, create an `AIProvider(id:company:product:privacyPolicyURL:)`.

The strings are `LocalizedStringResource`s, so they're picked up by your app's String Catalog and translated with the rest of your app.

### Gate the call

```swift
do {
    let summary = try await consent.requireConsent(for: .anthropic) {
        try await claude.summarize(text)
    }
    show(summary)
} catch AIConsentError.declined {
    // The user chose Not now, now or earlier. They aren't asked again
    // automatically; offer a button that calls `consent.requestConsent(for:)`.
} catch AIConsentError.dismissed {
    // The user closed the sheet without choosing. Nothing was recorded.
}
```

| Situation | What `requireConsent` does |
| --- | --- |
| Never asked, or the disclosure version went up | Shows the sheet and waits |
| Allowed | Runs your code |
| Not now (now or earlier) | Throws `.declined`, doesn't ask again |
| Sheet swiped away | Throws `.dismissed`, records nothing |
| No `.aiConsentPresenter` attached | Throws `.noPresenter` (a setup mistake) |

The closure runs on the caller's actor, so it can touch your view's state directly.

### Let users change their mind

```swift
Form {
    AIConsentSettingsSection(consent)
}
```

Each provider gets a row with its status ("Allowed", "Off", "Not asked yet", "Needs review") and a detail screen with an on/off switch and the full disclosure. With history turned on, the section also links to the consent history.

On iOS and visionOS, put your settings in a `NavigationStack` so the rows can open their pages. On macOS the pages open in a sheet with a Done button, so the section also works in a `Settings` window, which has no back button for pages.

To match the rest of your Settings, give the section your own heading and footer. The closures receive the kit's text, already translated:

```swift
AIConsentSettingsSection(consent) { title in
    MySectionHeading(title)
} footer: { note in
    Text(note).font(.footnote)
}
```

### Keep a consent history (optional)

```swift
let consent = AIConsentManager(disclosures: [.summaries], keepsHistory: true)

let records = consent.history          // newest first
let json = try consent.exportHistory() // for support requests or your own records
```

Every record stores the decision, the disclosure version, the date, and the exact text the user saw. The history never leaves the device unless your app sends it somewhere.

### Fall back to the on-device model (optional)

Add the `AIConsentGateOnDevice` product, then:

```swift
import AIConsentGateOnDevice

let answer = try await consent.requireConsent(for: .anthropic) {
    try await claude.summarize(text)
} orOnDevice: {
    try await OnDeviceModel(instructions: "Summarize in two sentences.").respond(to: text)
}

show(answer.value, onDevice: answer.source == .onDevice)
```

If the user allows the cloud provider, the first closure runs. After Not now, or when the sheet is closed, the on-device closure runs instead, and nothing leaves the device. If neither can run, it throws `AIUnavailableError`, which carries both reasons; show `error.onDevice.explanation` to tell the user what to do ("Turn on Apple Intelligence in Settings…").

To check before showing the feature:

```swift
let availability = OnDeviceModel().availability()   // for the user's current language
if !availability.isAvailable {
    Text(availability.explanation)
}
```

`OnDeviceModel` uses only the on-device `SystemLanguageModel`, never Private Cloud Compute, so "your data stays on this device" remains literally true.

### Branding

```swift
.aiConsentAppearance(AIConsentAppearance(
    icon: Image("AppIcon-Small"),
    tint: .indigo,
    footnote: "You can change this in Settings › AI."
))
```

You can also replace the whole sheet. Your view gets the request and a `respond` callback; call it with `.granted` or `.denied`:

```swift
.aiConsentPresenter(consent) { request, respond in
    MyConsentView(request: request, onAllow: { respond(.granted) }, onDecline: { respond(.denied) })
}
```

### Localization

The kit's own text is translated into English, Indonesian, Spanish, French, German, Brazilian Portuguese, Japanese, Korean, Simplified Chinese, Italian and Dutch. iOS picks the language from the languages **your app** supports, so a translation appears only if your app also lists that language in its localizations. Your disclosure text comes from your app, so translate it in your own String Catalog. The Indonesian text speaks to the user as "kamu", the informal "you" most Indonesian consumer apps use, so it sits naturally next to an app written the same way.

## Passing App Review: a checklist

> **This is practical guidance, not legal advice, and no guarantee of approval.** App Review decisions are Apple's. Check the current [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/#privacy) and your own legal obligations, which depend on your app and where you offer it.

**Consent flow**

- [ ] The consent screen appears **before** the first request to the AI provider, not after.
- [ ] It names the provider ("Anthropic (Claude)", not "our AI partner").
- [ ] It says exactly what is sent, and the list matches what your code sends. If you also send images, file names or account data, say so.
- [ ] Declining is as easy as allowing. No pre-checked boxes, no guilt-trip wording.
- [ ] Users can find and withdraw consent later (5.1.1(ii) requires "an easily accessible and understandable way to withdraw consent"). `AIConsentSettingsSection` covers this; make sure Settings is easy to reach.
- [ ] When you start sending something new, raise the disclosure `version` so users are asked again.

**Paid features must not depend on consent**

[Guideline 5.1.1(ii)](https://developer.apple.com/app-store/review/guidelines/#data-collection-and-storage) says: "Paid functionality must not be dependent on or require a user to grant access to this data." If a subscription unlocks an AI feature, a subscriber who declines cloud AI still needs a way to use what they paid for. Options:

- Run the feature on-device with `requireConsent(for:_:orOnDevice:)` (iOS 26+, supported devices and languages only; see the limits below).
- Offer a non-AI version of the feature (for example, a manual or rule-based summary).
- Don't sell the AI feature as the paid functionality itself.

**Privacy policy**

- [ ] Names each AI provider that receives data, and what it receives.
- [ ] Says why (the purpose), and links to or summarizes the provider's own data-use and retention terms.
- [ ] Says how users withdraw consent in the app.
- [ ] The URL in your disclosure (`appPrivacyPolicyURL`) and in App Store Connect is the same, live page.

**App Privacy labels in App Store Connect**

- [ ] Declare the data your app sends to the AI provider. Apple counts data as "collected" when it leaves the device and is kept longer than needed to answer the request in real time, so check your provider's retention terms (API providers often keep requests for a while for abuse monitoring).
- [ ] Choose the matching data types (often **User Content**) and the purpose (usually **App Functionality**), and say whether it's linked to the user's identity.
- [ ] Update the labels whenever your disclosure version changes.

**App Review notes**

- [ ] Explain where the AI feature is and how to trigger the consent screen, for example: "Tap Summarize on any document. The first time, a screen asks for permission to send the selected text to Anthropic (Claude). Withdraw it in Settings › AI services."
- [ ] Say what happens if the reviewer declines (for example, "the summary is created on the device instead").
- [ ] If the feature needs an account or a subscription, provide a demo account.

## On-device vs cloud AI

| | Cloud (for example Claude) | On-device (Apple Foundation Models) |
| --- | --- | --- |
| **Privacy** | Data goes to the provider; needs consent | Stays on the device |
| **Cost** | Pay per request | Free |
| **Offline** | No | Yes |
| **Quality** | Large models: better reasoning, longer and more nuanced answers | Smaller model: good for summaries, extraction and short rewrites; weaker at complex reasoning and world knowledge |
| **Devices** | Any device with internet | Apple Intelligence devices, iOS/macOS/visionOS 26+, with Apple Intelligence turned on and the model downloaded |
| **Languages** | Most languages, including Indonesian | A fixed list; **Indonesian is not supported** (see below) |
| **Context** | Large context windows | Small context window; long texts must be split |

**Languages.** On macOS 27.2 with the iOS 27.2 SDK, the on-device model reported 24 languages: Danish, Dutch, English (several regions), French (France and Canada), German, Italian, Japanese, Korean, Norwegian Bokmål, Portuguese (Brazil and Portugal), Simplified and Traditional Chinese (including Hong Kong), Spanish (several regions), Swedish, Turkish and Vietnamese. Indonesian, Malay and Thai are not on the list; Apple's [Apple Intelligence language page](https://support.apple.com/en-us/121115) agrees. The list changes between releases, so `OnDeviceModel.availability()` checks it at runtime and reports `.unsupportedLanguage` with an explanation instead of producing a poor answer.

## Known limits

- The kit records consent. It doesn't inspect what your closure sends; keeping the disclosure accurate is up to you.
- Consent is stored per device (in `UserDefaults` by default). To sync it, implement `ConsentStore`.
- Early iOS 26 **beta** builds lack some Foundation Models functions that the SDK marks as available since iOS 26.0, and calling them crashes. Released iOS 26 versions are fine (checked against iOS 26.4.1). Test the on-device path on a released OS.
- watchOS is not supported in v1.

## How this differs from AIConsentKit

[Natty2027/AIConsentKit](https://github.com/Natty2027/AIConsentKit) is a separate project that also helps with 5.1.2(i). It's a complete AI client: it makes the provider requests itself and adds streaming, redaction and cost controls. If you want a batteries-included client, take a look at it.

AIConsentGate takes a narrower approach:

- **Gate only.** Your app keeps its own networking and AI client; the kit only decides whether a call may run.
- **Several providers**, each with its own consent and its own explicit disclosure version.
- **"Not now" and "closed the sheet" are different**, so a swipe doesn't count as a refusal.
- **Local consent history** with export.
- **On-device fallback** with Apple's Foundation Models, including language checks.
- **11 languages** included, Indonesian among them.

## Demo app

Open `Demo/AIConsentDemo.xcodeproj` and run it on an iOS 17+ simulator or device. It shows the consent screen, a gated call, the on-device fallback, and withdrawing consent and viewing history in Settings. The cloud call is simulated, so there's no API key to set up and nothing leaves the device. Launch with the `-resetConsent` argument to start as a fresh install.

## Running the tests

```bash
swift test
```

## Author

Made by **Pieter Natanael**, an iOS developer in Bali who builds AI features into iOS apps, including **Just Tell Me** ([iPhone and iPad](https://gogoodmood.com/apps/en/just-tell-me/), [Mac](https://apps.apple.com/app/id6476756767?mt=12)), a reading app with Claude-powered summaries and read-aloud.

Need help with an App Review rejection under 5.1.1 or 5.1.2, or want a private, App Store–ready AI feature in your app? [Hire me on Upwork](https://www.upwork.com/freelancers/~0138970df6d9b345cf).

- GitHub: [@PieterNatanael](https://github.com/PieterNatanael)

## License

MIT. See [LICENSE](LICENSE).
