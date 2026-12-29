# Salon NUI

This page is already wired into nayzeee-salon: `client/ui.lua` sends the messages and answers the callbacks below. Open `web/index.html` in a browser. Use Preview in the lower right or keys 1–9 to change screens. Open Preview again for contextual controls such as changing the consultation service, trimming a section or advancing a manicure step. Escape closes the current view. Browser actions use local demo data that resets on reload.

## Screen messages

Send `{action='open', screen='manicure', data={...}}` to select a screen. Use `{action='update', data={...}}` to patch the current state. Use `{action='toast', message='Order received'}` for feedback. Use `{action='close'}` to hide everything and release focus in your own script. To return to just the shift bar after a service, open `shift`.

```lua
SendNUIMessage({
    action = 'open', screen = 'manicure',
    data = {
        request = { client = 'Camille Brooks', service = 0, shape = 2, length = 1, shade = 0, mood = 1 },
        mani = { step = 0, count = 0 }
    }
})
SendNUIMessage({ action = 'update', data = { mani = { step = 5, count = 10 } } })
```

All choice IDs start at zero. Use sequential Lua tables starting at 1 for array containers. Each array update replaces the entire array. Send complete service state when changing clients. Money is in dollars and colours use #RRGGBB.

| Key | Example data fields |
|---|---|
| shift | `shift={clean=86,served=12,rating=4.8,revenue=1840,seconds=1122,running=true}` |
| consult | `request={client='Camille',service=1,style=3,mood=0}` |
| manicure | `request={shape=2,length=1,shade=0}, mani={step=5,count=7}` |
| mix | `request={dye=2}, bowl={drops={2,2,3},whisked=true,colour='#ce7e3a',test='#ce7e3a'}` plus stock. Send false to clear test or colour. Without colour, the preview averages RGB values. |
| cut | `request={style=0}, remaining={46,72,12}` in left, middle, right order. At 15% or less the bars warn the stylist. |
| results | `request={shape=2,dye=2}, result={service=0,score=94,grade='A',base=250,percent=96,tip=45,nails={100,92,96,100,90,95,100,81,88,98},sections={96,98,88},mixed='#bd6234'}`. Send scores from 0–100 for the left hand then right, thumb to pinky. Payout displays base × percent / 100 + tip. |
| desk | `tab=0,owner=true,submitted=false,portrait=7,applicants={{id=51,name='Evelyn',portrait=7,commission=35,note='Colour specialist'}}` plus stock. Portraits accept bundled IDs 0–8, an HTTPS image URL or PNG, JPEG or WebP data URL. |
| kiosk | `selection={shape=2,shade=0,design=-1,length=1}`. Use -1 for colour only. |

Set `shiftOn=true` to keep the shift HUD above consultation, cut and mix. Manicure always excludes the timer. Stock is a single 25-value array of bottle counts from 0 to 5, dyes first and polishes second. Example Lua field

```lua
stock = {5,3,4,2,0,5,4,3,3,2,4,1,5, 4,5,3,1,4,2,5,0,3,4,2,5}
```

## Callback contract

| Callback | JSON fields | Expected integration |
|---|---|---|
| close | screen | Release focus. A successful reply hides the view. |
| accept, decline | none | Resolve the pending client and open the next screen. |
| requestService | service, style, dye, shape, length, shade, design | Use the relevant fields for the requested service. |
| printNails | shape, shade, design, own | Validate choices, calculate $150 for colour or $250 with art, charge and apply. |
| addPigment, swapBottle | id | Return updated stock and bowl. |
| clearBowl, whisk, strandTest, applyColour, restock | none | Update bowl, stock or results. Clear the last test after changing a mix. |
| takePortrait | none | Capture a portrait and return data.portrait. Keep the portrait associated with the player. |
| applyJob | commission, note | Save the application and return data.submitted. |
| hire, declineApplicant | id | Check owner access, resolve the application and return the updated applicants list. |
| orderSupply | quantities | Bottles picked for the truck, 25 numbers in stock order. |

The front end displays the state your resource sends. Implement gameplay, permissions, billing, payout and persistence in your resource. Validate every action on the server, including prices, inventory, commissions and hiring rights.

## Index order

- Service and result tabs — Manicure, Haircut, Hair Colour.
- Desk tabs — Look Book, Colour Studio, Nail Studio, Work Here, Hire, Inventory. Hire is visible only with owner access.
- Mood — Excited, Happy, Normal, Annoyed, Angry.
- Shape — Square, Round, Almond, Coffin, Stiletto. Length — Short, Medium, Long.
- Steps — Prep, Glue & Tips, UV Lamp, Cut to Length, Pick Polish, Paint, File Shape, Finish.
- Hair — Short Bob, Daphne, Medium Length, Alana, Metsi, Short Fluffy Ponytail, Sienna.
- Dyes — Black, Ash, Copper, Gold, Lightener, Chestnut, Honey, Espresso, Cherry, Rose, Violet, Indigo, Teal.
- Polish — Classic Red, Burgundy, Blush, Rose, Nude, Coral, Pearl, Midnight, Lavender, Ocean, Plum, Mint.
- Art — French Tip, Gold Glitter, Love Hearts, Starry, Daisies, Butterfly, Cherries, Smiley, Polka Dots, Leopard, Checkerboard, Swirl.


## Added for nayzeee-salon

`app.js` is the original interface, extended in place. `extras.js` and `extras.css` hold what is new around it: the guide card on the right and the key prompt.

| Message | Fields |
|---|---|
| `open` `colour` | `request={dye=2}, progress={label='Rinsed',value=60}`. Shown while washing and painting. |
| `guide` | `data={title,hint,value,rows={{'Blades','31 cm'}}}`. value runs 0–1. Without data the card hides. |
| `prompt` | `data={key='E',title,sub,also={key='G',text}}`. Without data it hides. |
| `portrait` | `txd` of a transparent headshot. The page answers with `portraitReady {image}`. |

| New state | Used for |
|---|---|
| `price` | Service price on the consultation |
| `spare` | 25 numbers: bottles in the stock room |
| `front={staff,duty,open,hasOwner,onDuty,bank,percent,canOrder,team,bookings,booking,deliveries}` | Front Desk and Team, and which tabs are visible |
| `report={today,days,pay,log}` | Earnings, asked for when the owner opens it |
| `result.share`, `result.earned` | A stylist on commission sees their own payout |
| `result.paid`, `result.refund`, `result.tips` | The same screen for the customer, with tip buttons |

| New callback | JSON fields |
|---|---|
| ready | none. Answer with `data.catalog`: every name, colour and price. Sent once at the start. |
| clock, report, cancelBooking | none |
| acceptBooking, fire | id |
| tip | amount |

`own` on `printNails` is `{image, links}`, sent only for a custom design: a PNG or JPEG data URL of 800x480 with ten nails of 160x240, thumb to pinky, left hand above right, tips up, polish already underneath. `links` lists web pictures used in it. `studio.js` is the designer and `nailart.js` its stickers and patterns. The catalog fields `custom` (price, 0 hides the button) and `pictureHosts` control it.

`tab` 6 is the Front Desk. Emergency Restock buys one empty bottle, the target shade first. Swap Bottle closes the tray while the player walks the empty to the bin and brings a fresh one.
