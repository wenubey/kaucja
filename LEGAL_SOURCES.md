# Legal sources

The legal facts and the 16 WIOŚ (voivodeship environmental protection inspectorate) contacts that Kaucja relies
on. The complaint helper (Phase 6) builds its text on the legal facts, and the `wios_contacts` migration seeds its
rows from the WIOŚ table.

## Status

- Drafted from official sources on 2026-12-14.
- A row is binding only after the developer's sign-off (D-21). An unsigned row shows `—` in "Signed off", and
  nothing downstream may use it. To sign off, compare the row with its source and replace `—` with the date as
  YYYY-MM-DD.
- The act is the Act of 13 June 2013 on packaging and packaging waste management. Its consolidated text is
  **Dz. U. 2026 poz. 619**: an announcement (Obwieszczenie Marszałka Sejmu) of 30 April 2026, promulgated
  8 May 2026, ELI `DU/2026/619`, covering the law as of 29 April 2026. It is the latest of 9 consolidated texts.
  The text was taken from the official PDF at `https://api.sejm.gov.pl/eli/acts/DU/2026/619/text.pdf`.
- Re-check before sign-off: two amendments came after the consolidated text. Neither appears to touch
  art. 40g or art. 44, but confirm it.
  - Dz.U. 2026 poz. 1605, effective 2028-01-01 (state-aid procedure).
  - Dz.U. 2026 poz. 176, effective 2027-02-18 (KSH).

## Legal facts

| ID | Fact | Verbatim text | Source | Consolidated text | Checked | Signed off |
|---|---|---|---|---|---|---|
| L1 | art. 44 ust. 2: a shop with a sales area over 200 m² that sells drinks in deposit packaging must take part in the deposit system, at least by taking and refunding deposits and collecting empty packaging and packaging waste. | „Przedsiębiorca prowadzący jednostkę handlu detalicznego lub hurtowego o powierzchni sprzedaży powyżej 200 m2, w której użytkownikom końcowym są oferowane produkty będące napojami w opakowaniach na napoje objętych systemem kaucyjnym, jest obowiązany uczestniczyć w systemie kaucyjnym w zakresie co najmniej pobierania i zwracania kaucji oraz zbierania pustych opakowań i odpadów opakowaniowych.” | ISAP https://isap.sejm.gov.pl/isap.nsf/DocDetails.xsp?id=WDU20260000619; ELI https://eli.gov.pl/eli/DU/2026/619/ogl | Dz. U. 2026 poz. 619 | 2026-12-14 | — |
| L2 | art. 44 ust. 1 pkt 2: a shop with a sales area of 200 m² or less that sells drinks in reusable glass bottles up to 1.5 l (annex 1a poz. 3) must still take and refund deposits and collect the empty packaging. | Opening clause: „Przedsiębiorca prowadzący jednostkę handlu detalicznego lub hurtowego o powierzchni sprzedaży niewiększej niż 200 m2, w której użytkownikom końcowym są oferowane produkty będące napojami w opakowaniach na napoje objętych systemem kaucyjnym, o których mowa w: […] 2) poz. 3 załącznika nr 1a do ustawy – jest obowiązany do uczestniczenia w systemie kaucyjnym co najmniej w zakresie pobierania i zwracania kaucji oraz zbierania pustych opakowań.” Annex 1a poz. 3: „butelki szklane wielokrotnego użytku o pojemności do półtora litra” | ISAP https://isap.sejm.gov.pl/isap.nsf/DocDetails.xsp?id=WDU20260000619; ELI https://eli.gov.pl/eli/DU/2026/619/ogl | Dz. U. 2026 poz. 619 | 2026-12-14 | — |
| L3 | art. 40g ust. 1 pkt 4: the deposit system does not require proof of purchase to refund a deposit, so a shop may not demand a receipt. | „System kaucyjny: […] 4) nie wymaga okazania dowodu zakupu produktu w opakowaniu na napoje objętym systemem kaucyjnym w celu zwrotu pobranej kaucji.” | ISAP https://isap.sejm.gov.pl/isap.nsf/DocDetails.xsp?id=WDU20260000619; ELI https://eli.gov.pl/eli/DU/2026/619/ogl | Dz. U. 2026 poz. 619 | 2026-12-14 | — |
| L4 | Deposit amounts per item: single-use plastic bottle up to 3 l 0,50 zł; metal can up to 1 l 0,50 zł; reusable glass bottle up to 1.5 l 1,00 zł (Rozporządzenie MKiŚ of 8 July 2024, §1). | „§ 1. Wysokość kaucji za jedną sztukę opakowania wynosi dla: 1) butelek jednorazowego użytku z tworzyw sztucznych na napoje o pojemności do trzech litrów, włącznie z ich zakrętkami i wieczkami z tworzyw sztucznych, z wyłączeniem szklanych lub metalowych butelek na napoje, których zakrętki i wieczka są wykonane z tworzyw sztucznych – 0,50 zł; 2) puszek metalowych o pojemności do jednego litra – 0,50 zł; 3) butelek szklanych wielokrotnego użytku o pojemności do półtora litra – 1,00 zł.” | Rozporządzenie MKiŚ z 8 lipca 2024 r., Dz.U. 2024 poz. 1046 (in force), https://api.sejm.gov.pl/eli/acts/DU/2024/1046/text.pdf | Dz.U. 2024 poz. 1046 (original text; ELI lists no amendments, so there is no consolidated text) | 2026-12-14 | — |
| L5 | MKiŚ cash guidance (guidance, no article number): the deposit is refunded in cash; the packaging need not come from that shop; no receipt is needed; a shop that must take part in the system has to accept packaging without a machine too. | „masz prawo do zwrotu kaucji w formie pieniężnej.” Also: „opakowanie nie musi pochodzić z tego konkretnego sklepu […]; nie potrzebujesz paragonu”; „sklep objęty obowiązkiem uczestnictwa w systemie kaucyjnym ma obowiązek przyjąć opakowania także bez użycia automatu”. | gov.pl/web/klimat, „Co zrobić, gdy nie działa butelkomat? Sprawdź, jak odzyskać kaucję!” (20.02.2026), https://www.gov.pl/web/klimat/co-zrobic-gdy-nie-dziala-butelkomat-sprawdz-jak-odzyskac-kaucje | n/a (ministry guidance, not law) | 2026-12-14 | — |
| L6 | WIOŚ is the competent authority: art. 56 ust. 1 pkt 14 and 14a penalise breaches of art. 44 ust. 1 and ust. 2; under art. 58 ust. 1 the penalties in art. 56 ust. 1 pkt 1–10b, 10d–10q and 12a–16 are imposed by decision of the competent voivodeship inspector. The MKiŚ letter to the RPO of 3.12.2026 routes a complaint about a specific shop to the WIOŚ where the shop is, and recommends first contacting the shop staff. | art. 58 ust. 1: „w drodze decyzji, właściwy wojewódzki inspektor ochrony środowiska”. MKiŚ letter to RPO (3.12.2026): „zgłoszenie dotyczące nieprawidłowości w konkretnej jednostce handlowej należy kierować do wojewódzkiego inspektoratu ochrony środowiska właściwego ze względu na miejsce położenia sklepu, w którym doszło do zdarzenia.” | Act: ISAP https://isap.sejm.gov.pl/isap.nsf/DocDetails.xsp?id=WDU20260000619; letter: https://bip.brpo.gov.pl/sites/default/files/2026-12/Odpowiedz_MKiS_uwagi_do_systemu_kaucyjnego_03_12_2026.pdf | Dz. U. 2026 poz. 619 (art. 56, art. 58); the letter has none | 2026-12-14 | — |

## WIOŚ contacts

| TERYT | Voivodeship | Inspectorate | Complaint URL | Email | Checked | Signed off |
|---|---|---|---|---|---|---|
| 02 | dolnośląskie | WIOŚ we Wrocławiu | https://www.wroclaw.wios.gov.pl/ | wios@wroclaw.wios.gov.pl | 2026-12-14 | — |
| 04 | kujawsko-pomorskie | WIOŚ w Bydgoszczy | https://wios.bydgoszcz.pl/ | wios@wios.bydgoszcz.pl | 2026-12-14 | — |
| 06 | lubelskie | WIOŚ w Lublinie | https://www.wios.lublin.pl/ | sekretariat@wios.lublin.pl | 2026-12-14 | — |
| 08 | lubuskie | WIOŚ w Zielonej Górze | https://www.zgora.wios.gov.pl/ | wios@zgora.wios.gov.pl | 2026-12-14 | — |
| 10 | łódzkie | WIOŚ w Łodzi | https://www.wios.lodz.pl/ | sekretariat@wios.lodz.pl | 2026-12-14 | — |
| 12 | małopolskie | WIOŚ w Krakowie | https://krakow.wios.gov.pl/ | wiosinfo@krakow.wios.gov.pl | 2026-12-14 | — |
| 14 | mazowieckie | WIOŚ w Warszawie | https://www.gov.pl/web/wios-warszawa | warszawa@warszawa.wios.gov.pl | 2026-12-14 | — |
| 16 | opolskie | WIOŚ w Opolu | https://www.gov.pl/web/wios-opole | poczta@opole.wios.gov.pl | 2026-12-14 | — |
| 18 | podkarpackie | WIOŚ w Rzeszowie | https://www.gov.pl/web/wios-rzeszow | wios@wios.rzeszow.pl | 2026-12-14 | — |
| 20 | podlaskie | WIOŚ w Białymstoku | https://www.gov.pl/web/wios-bialystok | sekretariat@bialystok.wios.gov.pl | 2026-12-14 | — |
| 22 | pomorskie | WIOŚ w Gdańsku | https://www.gov.pl/web/wios-gdansk | sekretariat@gdansk.wios.gov.pl | 2026-12-14 | — |
| 24 | śląskie | WIOŚ w Katowicach | https://www.gov.pl/web/wios-katowice | sekretariat@katowice.wios.gov.pl | 2026-12-14 | — |
| 26 | świętokrzyskie | WIOŚ w Kielcach | https://kielce.wios.gov.pl/ | sekretariat@kielce.wios.gov.pl | 2026-12-14 | — |
| 28 | warmińsko-mazurskie | WIOŚ w Olsztynie | https://www.gov.pl/web/wios-olsztyn | sekretariat@wios.olsztyn.pl | 2026-12-14 | — |
| 30 | wielkopolskie | WIOŚ w Poznaniu | https://poznan.wios.gov.pl/ | sekretariat@poznan.wios.gov.pl | 2026-12-14 | — |
| 32 | zachodniopomorskie | WIOŚ w Szczecinie | https://wios.szczecin.pl/ | wios@wios.szczecin.pl | 2026-12-14 | — |

- Source: GIOŚ, „Wojewódzkie Inspektoraty Ochrony Środowiska”,
  https://www.gov.pl/web/gios/wojewodzkie-inspektoraty-ochrony-srodowiska (BIP version 17.0, last edited
  07.08.2024). Each homepage was re-checked on 2026-12-14 (HTTP status, plus a page title check for gov.pl
  pages, because gov.pl returns soft 404s).
- Row 20: the listed https://www.bialystok.wios.gov.pl timed out on 2026-12-14, so the row uses the
  inspectorate's gov.pl page.
- Complaint URLs hold the homepages until the developer finds a dedicated "skargi i wnioski" (complaints and
  requests) page for an inspectorate.
- Emails are as GIOŚ lists them (2024). Their deliverability is untested.

## Notes for Phase 6

- The act has no article on cash or vouchers. The complaint text presents the cash rule as ministry (MKiŚ)
  guidance, without an article number (L5).
- On 22.10.2026 MKiŚ submitted an amendment project covering "małpki" (1 zł, glass up to 350 ml) and a single
  90-day voucher validity. It is not law. It is tracked as PKG-01 for v2.
