# Online event registration (WPForms + Stripe)

How The Bogey Club takes online sign-ups and payments for leagues and events.
Everything runs on what the site already has: **WPForms Pro** (payments,
emails, entries), the **Form Locker** add-on (spot limits, open and close
dates, passwords) and **Stripe** for card payments. No new plugins.

The rules we settled on:

- **Full payment when people register.** No deposits, no pay-on-arrival.
- **One form per capped event**, because Form Locker limits a whole form.
- **One person registers a team** and enters the teammates; everyone on the
  team gets the confirmation email.
- **Capped events close themselves** when full or on the deadline, and point
  to a free waitlist form.
- **Everything lives on the Leagues & Events page.** Each event is a row in the
  "Register for an event" list; tapping it drops down the dates, format and
  that event's form. No separate event pages. Links straight to an event open
  its row: `/leagues-and-events/#scrambles`, `#bogey-cups`,
  `#match-play-singles`, `#match-play-best-ball`, `#member-member`.

## 1. The events

| Event | Row on Leagues page | Who registers | Spots | Closes | Price | Status |
|---|---|---|---|---|---|---|
| Men's Night Season 2 (Feb 9 – Apr 27) | None (Golf Genius link) | Player | See note | Feb 8 | Set in Golf Genius | Already online |
| **2-Man Scramble** (Dec 28 – Jan 8) | `#scrambles` | Captain + partner | No limit | Jan 6, 11:59 pm | **$160 + 13% HST per team ($180.80); $20 deposit online, $160.80 at the club** (tournament entry + $50 cash pot; staff book a 1.5-hour round) | **Live: WPForms form 3588** (tested Dec 15) |
| 4-Man Scramble (Feb 5 – 14) | `#scrambles` | Captain + 3 | No limit | Feb 3 | Needed | Later |
| 2-Man Scramble (Mar 19 – 28) | `#scrambles` | Captain + partner | No limit | Mar 17 | $160 per team? | Later |
| Bogey Cups #2–#4 | `#bogey-cups` | Player, picks one or more cups | No limit | Day before each cup | Needed | Later |
| Match Play Singles | `#match-play-singles` | Player + handicap | **16**, then waitlist | **Sun Jan 10** | Needed | Later |
| Match Play 2-Man Best Ball | `#match-play-best-ball` | Captain + partner + handicaps | **16 teams**, then waitlist | **Sun Jan 10** | Needed | Later |
| Member Member Winter Finale (Sat May 1) | `#member-member` | Captain + partner (open to everyone) | **8 teams**, then waitlist | A date before May 1 | Needed | Later |

**Men's Night** already registers on Golf Genius, so it stays there. Note: the
Leagues page says 32 roster spots, and you said 16 players at 7 pm (more with
earlier tee times). Confirm which number is right before Season 2 opens.

## 2. Connect Stripe (once)

1. **WPForms → Settings → Payments.**
2. **Currency:** Canadian Dollar.
3. **Stripe:** click **Connect with Stripe** and sign in to the Stripe account
   the club already uses. If it already shows "Connected", skip this.
4. Turn on **Test Mode** while you set up the first form. Test card:
   `4242 4242 4242 4242`, any future expiry date, any CVC.
5. Turn Test Mode **off** before the page goes live.
6. **After switching Test Mode on or off, click Save Settings and flush the
   GoDaddy cache** (admin bar → GoDaddy Quick Links → Flush Cache). Until the
   cache is flushed, the page keeps loading Stripe in the old mode: a test card
   on a live page fails with "Your request was in live mode, but used a known
   test card".

## 3. Build the Scramble form

### Fastest: import the ready-made form

1. **WPForms → Tools → Import**. Under **WPForms Import**, choose
   `site/dist/wpforms-scramble-registration.json` and click **Import**.
2. Open the new **Scramble registration** form and check it against the
   settings below: the fields, **Payments → Stripe**, both **Notifications**
   and the **Confirmation**. Turn on **Settings → General → Enable AJAX form
   submission** if it's off (it keeps the "You're in!" message inside the
   Scrambles row instead of reloading the page).
3. Set **Form Locker** yourself (the import doesn't include it).
4. **Save**.

If the import fails or something is missing, build it by hand:

### By hand

**WPForms → Add New**, name it `Scramble registration`, choose **Blank Form**.

### Fields, in this order

| # | Field type | Label | Settings |
|---|---|---|---|
| 1 | Name | Your name | Format: Simple. Required |
| 2 | Phone | Your phone | Required |
| 3 | Email | Your email | Required |
| 3b | Single Line Text | Your handicap index | Required. Placeholder: `e.g. 12.4, or None` |
| 4 | Single Line Text | Partner's name | Required |
| 4b | Single Line Text | Partner's handicap index | Required. Placeholder: `e.g. 12.4, or None` |
| 5 | Email | Partner's email | Required |
| 6 | Single Line Text | When would you like to play? | Required. Placeholder: `e.g. Sat Jan 2, around 2 pm`. Description: `Any day from Dec 28 to Jan 8. We'll email you to confirm your tee time.` |
| 7 | Single Item (Payment Fields) | Deposit to hold your spot | Item Price: `20.00`. Item type: Pre-defined. Description: `Pay $20 now to lock in your team. It comes off your final total ($160 + HST per team) and you pay the rest at the club when you play.` |
| 8 | Total (Payment Fields) | Total | |
| 9 | Stripe Credit Card (Payment Fields) | Card | Required |

Optional: in each field's **Advanced** tab, put `wpforms-one-half wpforms-first`
on Your name, Your email and Partner's name, and `wpforms-one-half` on Your
phone and both handicap fields, to put them side by side like the page preview.
Partner's email stays full width.

### Settings → General
- **Submit Button Text:** `Register`
- **Submit Button Processing Text:** `Processing payment…`
- **Advanced → Enable AJAX form submission:** on

### Payments → Stripe
- **Enable one-time payments:** on
- **Payment Description:** `2-Man Scramble, Dec 28 – Jan 8`
- **Stripe Payment Receipt:** Your email
- **Customer Email:** Your email. **Customer Name:** Your name

### Settings → Form Locker
- **Form scheduling:** end date `January 6, 2027, 11:59 pm`.
  Closed message: `Registration for the 2-Man Scramble is closed. Call (905) 235-4653 and we'll see if we can still fit you in.`
- **Entry limit:** no cap on the number of teams.
- **User Entry Limit (max 2 entries per player):** turn on, limit by **email
  address**, **2** entries, period **per ~365 days** (set Dec 15). This stops one person registering more than 2
  teams. It only checks the registering player's email, so a player listed as
  a partner on other teams isn't caught: staff check the entries list (export
  to CSV, sort by name) and refund any third entry. Don't limit by IP address:
  everyone registering on the club's Wi-Fi would share one.
- **One form per scramble.** Because the limit runs for a year, **duplicate**
  this form for the 4-Man (Feb 5–14) and the March 2-Man scramble so each
  count starts fresh, then update the price, dates, HST, emails and Form
  Locker dates on the copy and send Claude the new form number.

**Deposit (from Dec 17):** the scramble form takes a **$20 deposit** per team
to hold the spot, with no HST line. The full price stays $160 + HST per team
($180.80); staff take the rest, **$160.80**, at the bar (Lightspeed) when the
team plays, after taking off the $20 deposit. Ask your accountant how to
record HST on the deposit.

### Settings → Notifications

**From Email must be `golf@thebogeyclub.com`** on every notification, not
"Site Administrator Email". With the admin address, no emails were delivered
(found in testing, Dec 15).

**Notification 1: to staff**
- Send To: `golf@thebogeyclub.com,jake@thebogeyclub.com`
- Subject: `New scramble team: {Your name} + {Partner's name}` (use **Show Smart Tags** to insert the fields)
- From Email: `golf@thebogeyclub.com`
- Reply-To: Your email
- Message: `{all_fields}`

**Notification 2: to the team** (click **Add New Notification**)
- Send To: Your email, Partner's email (both smart tags, comma between)
- From Name: `The Bogey Club`. From Email: `golf@thebogeyclub.com`. Reply-To: `golf@thebogeyclub.com`
- Subject: `You're registered: 2-Man Scramble at The Bogey Club`
- Message: paste all of `site/dist/EMAIL-SCRAMBLE-CONFIRMATION.txt` (a styled
  HTML email: "You're in!", a details box, what's next, a Get directions
  button). It already contains the smart tags for the names and requested
  time. Preview: `site/review/email-scramble-confirmation.png`.

### Settings → Confirmations
- Type: Message
- `You're in! We've emailed you and {Partner's name} a confirmation, and we'll be in touch shortly to confirm your tee time.`

**Save**, then note the form's number: it's in **WPForms → All Forms** in the
Shortcode column, e.g. `[wpforms id="1234"]`. Send it to Claude, who puts it
in `EVENT_FORMS` in `site/build.sh` and rebuilds the Leagues page file. Until
then the Scrambles row shows "Online registration opens soon. Call or email
to sign up."

## 4. Put it on the Leagues page

1. Re-paste `site/dist/ELEMENTOR-PASTE-LEAGUES.txt` into the Leagues & Events
   page's HTML widget (replace everything in it). **Update**.
2. Each time a new event's form is ready, send Claude its number; you get a
   new Leagues file to paste, with that event's row showing its form.
3. Flush the GoDaddy cache.

## 5. Test before announcing it

1. With Stripe in Test Mode, register a fake team using your own two email
   addresses and the test card.
2. Check: both emails arrive, the staff email arrives, the entry shows in
   **WPForms → Entries**, and the payment shows in **WPForms → Payments**.
3. Delete the test entry, turn Test Mode off, and do one real $20
   registration if you want to be sure live payments work (refund it in Stripe).

## 6. Staff routine

For each scramble registration:

1. The "New scramble team" email arrives.
2. Book a 1.5-hour bay in GolfBooking for the requested time, marked as a
   prepaid scramble round.
3. **Reply all** to confirm the tee time (the reply goes to the captain).
4. The full team list is **WPForms → Entries → Scramble registration**.
   **Export (CSV)** gives you a spreadsheet for the leaderboard and payouts.

Refunds are done in the Stripe dashboard (or from the payment in
**WPForms → Payments**).

## 7. Capped events (Match Play, Member Member): how they'll work

Built the same way as the scramble, plus:

- **Form Locker → Entry limit:** total entries `16` (Match Play) or `8`
  (Member Member). The limit message says it's full and links to the waitlist.
- **Form Locker → Schedule:** closes on the sign-up deadline (Match Play:
  Sunday January 10, 11:59 pm). When a form closes, the row shows the
  closed message in place of the form.
- **Handicap fields (net match play):** a Number field `Handicap index`, plus
  a checkbox `I don't have a handicap index, please contact me`.
- **Waitlist form** (one for all events, no payment): name, email, phone,
  partner's name, and a dropdown for the event. Sends a staff notification
  and a "You're on the waitlist" email.
- **When someone drops out:** refund them in Stripe but **don't delete their
  entry** (star it or add a note), so the public form stays closed. Then
  email the next person on the waitlist the password to a copy of the form
  (**Duplicate** the form, turn on **Form Locker → Password**). Give them 48
  hours to pay before moving on to the next name.

## 8. Still needed from the owner

- [ ] **Refund policy.** Needed before taking payments; the footer's
  `/cancellation-policy/` link is currently broken. A starting point to edit:
  *Entries are refundable in full until the sign-up deadline (or 48 hours
  before the event window opens). After that, entries aren't refundable, but
  if we fill your spot from the waitlist we'll refund you in full. Scramble
  tee times can be moved within the event window.*
- [ ] Prices: Bogey Cups (and an all-cups price?), 4-Man Scramble, Match Play
  Singles, Match Play Best Ball, Member Member.
- [ ] Men's Night: 32 roster spots or 16?
- [ ] How do Member Member flights get set (by handicap)?
- [ ] Confirm staff book the scramble bay time (assumed above).
