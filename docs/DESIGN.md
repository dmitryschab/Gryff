# Gryff design guide

One Flutter app, three roles: customer, restaurant, courier. First city: Basel.
Working feel: as easy as Wolt, a bit of Bolt's directness, but its own face.

## The idea: a griffin's-eye view

A griffin flies over the city and sees everything from above. So does the app.

- Every dish is a **round plate seen from straight above**, cut out, sitting on a flat colour.
- The map is seen from above, and so are the bikes and cars that move on it.
- Each restaurant owns one **plate colour**. Its card, page header and dish sheets use it.
- The rest of the app stays white and black (Basel's own colours) with one blue, so the food carries the colour.

This is the one bold thing. Everything around it stays quiet.

## Colour

| Token | Hex | Use |
|---|---|---|
| `ink` | #000000 | headlines, main text, icons |
| `paper` | #FFFFFF | background |
| `cobalt` | #1B3CFF | main action, active state, route line. White text on it |
| `cobaltSoft` | #E8ECFF | selected chip, quiet highlight |
| `mist` | #F2F4F8 | input and quiet button fill, page background of the restaurant role |
| `line` | #E3E6ED | hairlines, only between list rows |
| `slate` | #596072 | secondary text |
| `gold` | #FFC21A | rating, tip, waiting |
| `leaf` / `leafDeep` | #0E9F5B / #087443 | open, done / small green text |
| `brick` | #D93A1E | decline, sold out, late |

Courier role is dark because it is used at night on a handlebar or dashboard:
`night` #0A0D14 background, `nightCard` #151A26, `nightLine` #262D3D, text white, secondary #A3ACC0,
`cobaltBright` #6C86FF for text and lines on dark.

Plate colours: salmon #FF9C8A, mustard #F7C548, mint #A8E6CF, sky #A9CCFF, tomato #FF7A5C,
lilac #CDB7FF, matcha #C5DB7A, butter #FFE08A, rose #FFB3CC, aqua #9BE3E6, peach #FFC49B, clay #E8B79A.
Text on a plate colour is always `ink`.

## Type

One family, two widths. Archivo is a grotesque, a nod to Basel's own type history
(Helvetica was drawn next door in Münchenstein).

- `ArchivoWide` 800/900: screen titles, restaurant names, big numbers. Tight tracking, tight leading.
- `Archivo` 400 to 800: everything else. Prices and times use tabular figures.

Use `GText` styles from `lib/ui/theme.dart`. Do not set font sizes by hand.

## Shape and depth

- Radius follows size: sheet 28, card 20, button and field 16, small tag 8, chips and plates fully round.
- Cards have no shadow. Flat colour or white with space around it does the grouping.
- Only things that float over other content (basket bar, sheets on a map) get one tight shadow.
- No gradients.

## Layout

Left-aligned. 20 px side margin. 4 px grid. Touch targets at least 48 px, main buttons 56 px high,
courier actions 64 px. One main action per screen, at the bottom, within thumb reach.

## Motion

Three moments, nothing else moves by itself:

1. Adding a dish: the plate rolls into the basket bar.
2. A ride: the vehicle glides along the street and turns with it.
3. Delivered: a burst of Räppli (Basel carnival confetti).

Everything respects "reduce motion".

## Words

Plain, short, active. Sentence case. The button says what happens: "Place order", "Send to Luca", "Picked up".
The same action keeps the same word everywhere. Errors say what to do next.
No capitals-only labels, no middle dots between facts (use spacing or an icon), no arrows in button text.
Every string exists in English and German through `context.tr('English', 'Deutsch')`.
German follows Swiss spelling: "ss", never "ß". Customers are "du", restaurants and couriers too.
Money is `CHF 24.50`. Distances under 1 km in metres, times in minutes.
