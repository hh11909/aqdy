# Product & Technical Specification: Aqdy (عقدي)
## 1. Executive Summary
Aqdy is an AI-powered mobile legal assistant designed to democratize contract review. Users can upload images or PDF documents of contracts, and the AI analyzes them for scams, exploitation, and fairness between all parties, providing clear explanations and generating read-only PDF copies with no editable entries.

- Platform: Mobile (iOS & Android)

- Design System: Google Gemini-inspired aesthetic (minimalist, modern, subtle blue/purple gradient accents, soft rounded corners).

- Localization: Full bilingual support for English (LTR) and Arabic (RTL).

- Theming: System-adaptive Light Mode and Dark Mode.

## 2. Core AI Functional Requirements
The underlying LLM and document-processing pipeline must execute the following workflow upon receiving contract files (images/PDFs) and optional user text context:

- OCR & Document Parsing: Extract text accurately from uploaded photos or scanned PDFs in both Arabic and English.

- Scam & Loophole Detection: Scan clauses for fraudulent patterns, hidden fees, or predatory legal traps.

- Exploitation Analysis: Explicitly evaluate and answer the core prompt: "Is there any exploitation in these papers?" with a clear risk rating (Low, Medium, High).

- Bilateral Safety Check: Verify that rights, obligations, and termination clauses are balanced and safe for both parties involved in the contract.

- Simplified Explanation: Translate complex legalese into a structured, easy-to-understand Markdown breakdown.

- Read-Only PDF Generation (No Entries): Compile the finalized, reviewed contract text into a clean, non-editable (flattened) .pdf document containing no entries (no fillable form fields, interactive inputs, or editable blocks) available for download and sharing.

## 3. Navigation Architecture
The app utilizes a Side Navigation Drawer accessible from the main chat interface.

- Drawer Components:
New Chat Button: Resets the active session and returns to Screen 1 (Default View).

- History & Recent Contracts:

  - Chronological list of past contract analyses.

- Search Bar: Real-time keyword filtering by contract title or content.

  - Filter Chips: Filter by risk level (e.g., Safe, Flagged), date, or contract type.

- Navigation Tabs:

  - Notifications (Routes to Screen 2)

  - Remind Me (Routes to Screen 5)

- Pinned Profile Footer:

  - User Avatar (Circular).

  - Username (Bold).

  - Subscription Tier Subtitle directly beneath the username (e.g., Standard or Pro).

  - Settings Gear Icon next to the profile details (Routes to Screen 3).

## 4. Screen-by-Screen Specifications
### Authentication Screen A: Login Screen
- Email & Password Form:

  - Email input field.

  - Password input field (with visibility toggle).

  - Primary Login button.

- Google Authentication:

  - Button labeled "Continue with Google" to sign in via Gmail/Google account.

- Navigation: Link to switch to the Sign Up Screen.

### Authentication Screen B: Sign Up Screen
- Registration Form:

  - Full Name input field.

  - Gender selector.

  - Age input field.

  - Email input field.

  - Password input field.

  - Primary Create Account / Sign Up button.

- Google Registration:

- Button labeled "Sign up with Google" to register via Gmail/Google account.

- Navigation: Link to switch back to the Login Screen.

### Screen 1: Chat Screen (Main Interface)
The primary workspace where users interact with the Aqdy AI.

- Top Bar: Drawer menu trigger icon, current contract title (if active), and quick export PDF action button (once generated).

- Default State (Empty Chat):

  - Welcoming header with Gemini-style gradient typography.

  - Suggestion Chips/Buttons: Quick-start prompts (e.g., "Scan lease for hidden traps", "Check freelance contract fairness").

- Active Chat State:

  - Markdown Viewer: Renders rich text, bullet points, bold warnings, tables, and structured contract summaries cleanly in both LTR and RTL.

- Floating Input Bar (Bottom):

  - Rounded, elevated container floating above the bottom edge.

  - Attachment Icon: Opens camera, photo gallery, or file picker strictly restricted to image files (e.g., JPG, PNG, HEIC) and .pdf files only. All other file types (e.g., .docx, .txt, .xlsx, audio, video) must be disabled or rejected with a clear validation message.

  - Text Input: Multi-line expanding input for adding specific questions or context about the uploaded papers.

  - Send Button: Submits the valid files and prompt to the AI.

### Screen 2: Notifications Screen
- Layout: Clean, chronological feed of system and AI alerts.

- Functional Trigger: When a user uploads a multi-page contract and backgrounds the app, the backend processes the document asynchronously. Upon completion:

  - Triggers a native Local/Push Notification on the user's device.

  - Appends an unread notification item to this screen linking directly to the completed chat session.

### Screen 3: Settings Screen
- Grouped list view for application and account preferences:

  - User Information: Displays active account details with an Account Switcher modal/dropdown to toggle between multiple logged-in profiles.

  - Subscription: Displays current plan status; tapping navigates to Screen 4.

  - Theme Mode: Segmented control or selector for Light and Dark themes.

  - Language Selection: Toggle between English and Arabic (dynamically flips layout direction between LTR and RTL).

  - Add a Payment Method: Opens a Payment Method Modal Popup containing:

- Quick-Add Wallet Buttons (Top): Two buttons placed directly at the top of the card information form for PayPal and Google Pay.

- Card Information Form (Below): Fields for cardholder name, card number, expiration date, CVV, and a save/confirm button.

### Screen 4: Subscription Screen
- Layout: Side-by-side comparison cards or interactive tier switcher.

- Tiers:

  - Standard: Basic contract scans, standard AI speed, limited PDF exports per month.

  - Pro: Unlimited scans, deep exploitation & legal loophole analysis, priority processing, unlimited flattened PDF exports, and advanced contract reminders.

- CTA: Gradient action button to upgrade or manage billing via the configured payment method.

### Screen 5: Remind Me Screen
- Layout: List of upcoming and past contract-related reminders (e.g., renewal deadlines, notice periods).

  - Primary Action: Prominent "Create Reminder" button.

- Create Reminder Modal (Popup):

  - Reminder Name: Text input field.

  - Select Contract: Dropdown/searchable selector populated from the user's Contract History.

  - Date & Time Picker: Native wheel or calendar/clock selector.

  - Create Button: Validates inputs, schedules a local device alarm/notification, and closes the modal.

## 5. Non-Functional Requirements
- File Validation & Security: Client-side and server-side MIME-type validation ensuring only image files and .pdf documents are accepted in the Chat Screen. End-to-end encryption for all uploaded contract documents.

- PDF Integrity: Exported .pdf files must contain no entries (form fields flattened and permissions set to prevent unauthorized text editing).

- Performance: UI transitions must run at 60fps; skeleton loaders should be used while the Markdown viewer streams AI responses.
