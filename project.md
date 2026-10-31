**Build one complete product the way Apple does: a small device of your own (circuit board, firmware, enclosure) plus the iPhone app that pairs with it, and put it in real people's hands.**

My specific pick is a Bluetooth CO₂ monitor for the classrooms at your school. CO₂ is a good stand-in for how stuffy a room has gotten, so teachers get a widget that tells them when to open a window. You can swap in any problem a real person near you has. What matters is building the whole thing.

**Why this one.** Apple's edge is designing every layer (chips, hardware, software) so they feel like one product. Few projects a teenager can actually finish make you build all of those layers. It also matches how Apple's technical leaders rose. Apple has no CTO. Its current executive roster lists John Ternus as CEO, Craig Federighi heading software engineering, and Johny Srouji as chief hardware officer. Ternus, a mechanical engineer by training, became CEO on September 1, 2026, after starting on Apple's product design team in 2001. Srouji worked on processor design at Intel and IBM before joining Apple in 2008 to lead the A4, the first system-on-a-chip Apple designed itself. All of them started as hands-on engineers who shipped things. Building every layer now will show you which one you love, and that's the one to go deep on at university.

Putting it in front of real users also teaches the polish and reliability most student projects never reach. Lots of teens publish an app, but very few ship hardware that strangers depend on.

**The plan, now through June:**

1. **Nov–Dec, prototype:** Wire an ESP32-C6 microcontroller board to a CO₂ sensor on a breadboard. Sensirion's SCD41 is a popular sensor. Send the readings over Bluetooth to a bare-bones SwiftUI app.
2. **Jan–Feb, make the app excellent:**
   * Add charts, a home-screen widget, and an alert when the air goes stale.
   * Keep all data on the phone.
   * Add a demo mode that fakes the sensor. That self-contained version can be your Swift Student Challenge entry, since entries are interactive app playgrounds meant to be experienced within about three minutes.
   * The 2026 submission window ran February 6–28, and Distinguished Winners were invited to a three-day experience at Apple Park during WWDC, so watch for the 2027 announcement.
3. **Mar–Apr, make it a product:** Design a custom circuit board in KiCad (free) and have a board maker manufacture it. Then 3D-print an enclosure that looks like it belongs on a teacher's desk.
4. **May–June, ship it:**
   * Put 5–10 units in classrooms, with the school's permission.
   * Interview the teachers, fix what breaks, and release version two.
   * Write it up honestly, failures included. That write-up becomes your portfolio for university and internship applications.

Stretch goal: write the firmware in Embedded Swift, which runs on the C6, so the whole project is in one language.

The test of success is whether a teacher who isn't your friend is still using it a month later.