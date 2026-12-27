# Watts & Weights: game design

Status: design for version 0.1 and the plan for later versions.

A line that starts with **Call:** is a choice that the agent made. The human can
change each one.

## 1. The game in one page

You start with 850 dollars and an empty garage in January 2020. You build a PC
from real parts, train a small AI model, and sell access to it. The money buys
better parts. The garage becomes an office, then a data center.

- **Genre:** parody management simulation with hands-on building.
- **Player:** one person, offline, no account.
- **Platforms:** Windows, macOS, and Linux, as a standalone game.
- **Engine:** Godot 4 with typed GDScript only.
- **Length:** 8 to 12 hours for one campaign, then sandbox.
- **View:** 2D. A side view of each room, and a large cutaway of each machine.
- **License and price:** GPL-3.0, free, with no paid content.
- **Owner:** Paper Trail Development, the GitHub organization `ThePaperTrailTeam`. The
  repository name is `WattsAndWeights`. The credits, the README, and the release links
  name the organization. Each commit keeps the name of the human who wrote it.

### Tone

The game is a parody of the AI industry. The simulation is serious, and the world
around it is not.

- **About two of three jokes are dry.** The game says a strange thing with a straight
  face: "Your model answered 4,000 questions today. Some of them correctly."
- **About one of three is absurd.** These are for news, rivals, and rare events:
  "Omnivast puts AI in a toaster. The toaster has raised 40 million dollars."
- **The absurd part grows with the company.** The garage is almost normal. The data
  center is not.
- **Parts and numbers stay true.** No joke changes a specification or a formula.
- **A joke never hides information.** Each error and warning says the real problem
  first, and then it can be funny.
- **The target is the industry:** hype, benchmarks, investors, and launches. The target
  is not a real person or a real company.
- **Jokes do not repeat quickly.** Each event has several texts, and the game remembers
  which ones the player saw.

### What must be true

1. A part does what the real part does. Memory, speed, and watts all matter.
2. Each failure has a cause that the player can find.
3. The number that goes up is always visible, and it always feels earned.
4. The player builds the first PC in less than five minutes.

### What makes it a failure

- It becomes a clicker game where the parts are only bigger numbers.
- It needs a wiki before the first model earns money.
- The late game is a spreadsheet with no building.

## 2. The loops

| Loop | Time | What the player does |
|---|---|---|
| Moment | 10 to 60 seconds | Place a part, connect a cable, fix a fault, collect a result |
| Session | 5 to 15 minutes | Buy parts, build, train, release, watch the $/s rise |
| Stage | 1 to 3 hours | Reach the limit of a place, then move to a larger one |
| Campaign | 8 to 12 hours | Beat the rivals and choose an ending |

The main loop:

    Buy parts -> Build a machine -> Choose data -> Train -> Test -> Release
         ^                                                            |
         +---- $/s from subscriptions, API, and contracts <-----------+

Two jobs compete for the same hardware: **training** makes the next
model, and **serving** earns the money now. This is the central decision.

## 3. Time

One game day is 10 real seconds at normal speed.

| Mode | Speed | One game year | Use |
|---|---|---|---|
| Paused | 0 | | Build, buy, plan, and read |
| Slow | 0.5x | 2 hours | Watch a failure happen |
| Normal | 1x | 1 hour | Build and manage |
| Fast | 3x | 20 minutes | Wait for a delivery |
| Faster | 10x | 6 minutes | Wait for a training run |
| Very fast | 30x | 2 minutes | Save money for a large purchase |
| Super fast | 100x | 37 seconds | Skip a quiet period |

- The Space key pauses. The keys 1 to 6 select a speed. Plus and minus change it.
- The player can do everything during a pause, except let time pass.
- **Skip until:** run at super fast until a run ends, a delivery arrives, the cash
  reaches a chosen amount, or a chosen date comes.
- **Automatic slow down:** an important event returns the game to normal speed or
  pauses it. The player chooses which events do this.
- **Same result at each speed.** The simulation moves in steps of one game hour. A
  higher speed runs more steps, and never larger steps.
- At 30x and above, the room shows a time-lapse: light moves across the floor, the
  fans blur, and people move in quick steps.
- The $/s display always uses normal speed, so it does not jump with the speed.
- Parts go on sale at their real launch dates. Old parts lose value.
- **Call:** after the newest real part, the game continues with invented parts.
- **Call:** the game earns nothing after the player closes it. The option exists in
  sandbox.

## 4. Stages

| Stage | Place | Power limit | New problem | Exit goal |
|---|---|---|---|---|
| 1 | Garage | One 16 A circuit at 230 V, about 3.7 kW | Money and video memory | $50 a day |
| 2 | Full garage | A second circuit, for a price | Breakers, heat, noise | $1,000 a day |
| 3 | Office | 30 kW | Racks, network, rent, employees | $25,000 a day |
| 4 | Server hall | 500 kW | Redundant power, cooling, contracts | $500,000 a day |
| 5 | Data center | 20 MW and more | Grid, politics, large rivals | An ending |

The player keeps each old place. The garage PC can stay on until the end, and an
achievement rewards this.

### The garage loop

A play of version 0.2 showed three gaps: a long wait before the second PC, no use for the
last PCs, and no goal after the guide. These four things close them.

- **Repairs:** a neighbour brings a broken PC. The player finds the fault at the test bench,
  buys the part, and gets money. It fills the first wait with building, and it always pays
  more than the correct part costs.
- **Garage equipment:** fans, a vent, an air conditioner, and a second circuit. They have
  large effects, because heat and power are the problems of this stage. The air conditioner
  uses the same circuit as the PCs.
- **Compute rental:** a PC can rent its card to a company. It is steady and simple, and it
  pays less than users who fill the PC. Thus each PC has a use.
  A mail of Garage 2 tells about it on day 25, because a player who does not know it has
  nothing useful to buy.
- **Goals:** eleven goals lead from the second PC to a full garage. One shows at a time.
- **Fame** brings the users of a good model faster. Chapter 10 has its rules.

### The move to the hall

- **The offer** comes by mail on the morning after the goal of $2,000 a day. An old save with this
  goal gets it too. Nothing else changes before the player pays.
- **The price** is $60,000 for the deposit, the first rack, and the first power line. The garage
  and the office stay, and they still earn.
- **The rent** is $200 a day, and each rack adds $225. That is $425 with the first rack and $2,000 with all eight. The
  offer, the purchase of a rack, and the finances show it. The reason: a fixed rent of $2,000 took the full profit of a
  company that just reached the goal of $2,000 a day.
- **The first walk** starts with the payment. The hall is dark, and its three rows of lamps go on
  one after the other while the player walks in. A key or a click ends it at once. With less
  motion, the hall shows with no walk.
- **The ways:** G goes between the garage and the office, and H goes to the hall. In the hall, G goes
  to the office and H goes to the garage. A, W, D, and S work as in each other room.
- **The shop** sells server parts only to a company with a hall.
- **The goals** after the offer: the hall, the first server, the first order of copies, one full rack, the first money
  from the API, $3,000 a day, two full racks, a larger power contract, $5,000 a day, a second source of power, eight
  full racks, and $10,000 a day. Some halls with server cards get $10,000 a day a short time before they are full.
- **The lawyer:** the driver of a GeForce card does not permit a data center. A hall with such cards gets a very
  polite letter on day 21 and then each 90 days, with a fee of $25 for each card. The cards still work.
- **The status bar** shows the power of the place that draws the most of its limit.

### The server plans

- **Build one, order copies.** The player builds the first server by hand. The workbench and the paper
  of a server save its parts as a plan. The book holds 8 plans.
- **The program Server plans** shows what one copy costs, draws, and earns, and what the order does to
  the racks and to the main breaker. It warns before the player pays.
- **The price** of a copy is the price of its parts on that day and $250 for the builder. The player
  pays for the clicks that they do not make.
- **The delivery** is on the morning of the second day after the order. Each copy has its place from
  the moment of the payment, and nothing else can take this place.
- **The arrival:** a message tells it, and the new servers get their light one after another when the
  player looks at the racks. With less motion, all of them have light at once.
- **One command** starts or stops the service on all copies of a plan. A copy with a dead part stays out.
- **An old save** has no plans, and it works as before. If a part of an order is gone from the catalog,
  the order goes away and the player gets the money back.

### The API

- **Other companies send requests** to the live model and pay for each million tokens. The model needs
  a quality of 50. Only the PCs of the hall answer. A contract uses the office first and then the hall,
  and it always comes before the API. The subscribers get the room that is left.
- **The day:** the customers want the most at 14:00. At 02:00 they want 24 percent of it. The mean is 62 percent.
- **The market price** of a user is the pay of a contract, with 10 million tokens for a user and month:
  $7.56 for a million tokens at quality 60, and $18.90 at quality 70.
- **The customers** start with 450 users at the peak and grow by 0.45 percent each day. A price below the
  market brings them faster, up to three times. At most, 100 x (quality - 40) users come at the
  market price. A price above it keeps many of them away. The reason for these numbers: with 250 users and 1.2
  percent, the API took a full hall of server cards to $40,000 a day, and no other plan was near it.
- **An answer for each request:** if less than 90 percent of a day's requests get an answer, nobody new comes. Below
  60 percent, 3 percent of the customers leave each day.
- **The choice:** a low price fills a new hall, and a price of about 1.2 to 1.4 times the market earns the most in
  a full one. A hall that is busy with the API earns about as much as the same users in contracts.
- **The program API** opens and closes it, sets the price, and shows the 24 hours in a chart: the
  requests with and without an answer, and the room of the hall.
- **The effect `api_demand`** of an area changes how many customers want it.
- **An old save** has a closed API.

### The bank loan

- **One bank, one loan.** Brickwall Savings Bank writes at 08:00 on the first morning after the hall opens. An old
  save with a hall gets the letter too. The program Bank comes with it.
- **The amount** goes in steps of $10,000 up to $150,000. One payment is never more than the profit of 10 days, so the
  full loan needs about $1,319 a day. The bank looks at the profit and not at the cash, so a company
  below zero can also get a loan.
- **The cost** is 10 percent a year. The loan goes back in 12 equal payments, one each 30 days. For $150,000 this is
  $13,187 a month and about $8,250 of interest. The program shows all of it before the player signs.
- **Early payback** is possible at each hour, for the full rest. It costs nothing and saves the interest to come.
- **A missed payment** costs a fee of 5 percent of the payment, and the bank tries again after 7 days. The letters get
  less polite. The bank takes no PC and does not end the game.
- **The ledger** counts the interest and the fees as a cost. The borrowed money has its own kind, `capital`. It is
  not income, and no goal, profit, or record counts it. The money of an investor can use the same kind later.
- **The use:** a company with GeForce servers has 8 of them on day 5, and not on day 16. With server cards it is
  day 40, and not day 75.

### The night technician

- **The technician of the office** also repairs the hall, but there no work starts between 20:00 and 08:00, because
  the last bus to Harbor Road goes at 20:00. A repair that started before goes on. The office has no such hours.
- **The night technician** comes with the hall and works only there, from 20:00 to 08:00. The job has the same
  letter, wage, and last week of wages as the other jobs. The wage is $10 a day.
- **The spare parts:** each person orders a missing part for a PC that they see. A part that one person has in the hand
  is not free for the other one, and two people never repair the same PC.
- **The use** depends on the customers, and not on the size of the hall. In a year, this person brings $700 more than
  the wage in a hall of 16 servers, and $1,400 in one of 32. In a hall of 8 servers the wage is higher than the use,
  but one bad night can pay for a year. Spare parts on the shelf do a part of the same work.

### The shifts

- **A rack of the hall** has no shift, or a day and a night shift. The paper of the rack holds the choice.
- **The day** is from 08:00 to 21:00. The servers of the rack serve the live model: contracts, the API, and
  subscribers.
- **The night** is the 11 hours in which the API customers want less than the mean of the day, from 21:00 to
  08:00. The servers train one model together. The player chooses it in the training form, with the same rules
  as each other run. With no model for the night, the servers serve all night.
- **The run waits in the day** and loses nothing. The time left on the papers is the time of the clock.
- **At each change,** each server of the rack that is free, serves, or trains the model of the night gets its
  place. A server that somebody rents, or that trains a different model, keeps its job. A server that the
  player stops is free until the next change. A server that is too small for the model serves at night too.
- **The end of a run:** the servers serve again, and the shift stays. If the player ends the training or the
  shift, the progress is lost. The game asks first.
- **Copies** that arrive in a rack with a shift start to work at once.
- **The warning:** before the training starts, the form shows the users that the racks can serve at night, the
  contracts that get no service, and what this costs. When a shift takes the service from a contract, a message
  tells it one time. It also shows the part of the API requests that gets an answer. The player can still start.
- **The balance:** a shift earns more than a hall that only serves. In a small hall with no contracts it is
  the best choice. In a large hall, a fixed group of servers that always trains can earn more.
- **The lights** of the servers are brighter in the hours with many requests. A rack that trains is orange.
- **An old save** has no shifts.

### The power of the hall

- **The problem:** the hall starts with 50 kW, one line, and air cooling. A full hall of large servers draws
  about 56 kW, and its air units draw about 22 kW more.
- **The program Power** comes with the hall. It shows the load of each rack and of the cooling against the
  contract, the last 24 hours as a chart, and the four works with their price, their effect, and the reason
  when one is not possible.
- **The power contract** goes up in steps of 25 kW to 100 kW. A step costs $15,000 and takes 10 days. It
  then costs $2,400 each month, used or not. The contract goes down by one step at once when all servers and
  their cooling fit in the smaller one. The game does not give the $15,000 back.
- **The water cooling** costs $26,000 and $150 each month, and it takes 6 days. It draws 15 W for 100 W of
  heat, and air draws 40 W. The reason for 15: a pump moves heat with less work than a fan, and the cooler
  outside runs on cold sea air for most of the year. One loop takes 60 kW of heat from all eight racks.
- **The leak** comes about one time in 120 days, and never in the first days. It stops the water for 3 to 8
  hours, and the plumber costs $600. Air units that are still on the racks help with the power that is left.
- **The choice:** air is better in a hall that is not more than half full. Water is better when it saves a step
  of the contract.
- **The second line** costs $2,000 and $150 each month, and it takes 8 days. The hall goes on when one line is
  out. One of four cuts takes the whole harbor with both lines, and it is 14 hours longer. Each cut of Harbor Road is 4 hours
  longer than one of the street of the office. A letter tells its cause and its end.
- **The generator** costs $12,000 and takes 4 days. It starts at the end of the first hour of a cut, and the UPS
  of each rack covers that hour. The fuel costs $0.60 for each kWh, for 10 kW or more. A test run on the first
  day of each month costs $40.
- **The room** shows the generator between the cart and the bench. The pump of the water is beside the last
  rack, and its two pipes are on the floor in front of the racks. A leak leaves water on the floor.
- **An old save** with a hall has 50 kW, air, one line, and no generator. The garage and the office have none
  of this.

### The balance of the hall

`tools/balance/run_hall.sh` plays the hall with the real rules for 400 days, with 16 styles. These are the medians of
three games. The days count from the move, and the profit is for one day.

| Style | 8 servers | 32 servers | $5,000 a day | $10,000 a day | Profit, day 180 | Profit, day 400 |
|---|---|---|---|---|---|---|
| GeForce, all serve | 15 | 82 | 83 | - | $6,218 | $6,616 |
| GeForce, a part trains | 16 | 99 | 86 | 176 | $11,017 | $10,980 |
| GeForce, a part trains, loan | 5 | 59 | 56 | 238 | $8,316 | $10,980 |
| Workstation cards, a part trains | 61 | 151 | 103 | 192 | $8,851 | $11,466 |
| Workstation cards, a part trains, loan | 17 | 140 | 86 | 189 | $7,570 | $13,130 |
| Server cards, all serve | 58 | 210 | 85 | 204 | $8,461 | $10,860 |
| Server cards, a part trains | 75 | 226 | 85 | 181 | $9,896 | $18,393 |
| Server cards, a part trains, loan | 40 | 186 | 83 | 150 | $11,289 | $21,356 |
| Server cards, shifts | 61 | 241 | 100 | 211 | $6,920 | $13,555 |
| Server cards, no contracts | 101 | - | - | - | $1,242 | $1,974 |
| Careless, loan | 15 | 51 | - | - | $3,292 | $2,950 |

- **The cards:** a GeForce server pays its price back first, in about 60 days. A server card takes 100 to 130 days, but
  it earns more than two times as much in the same place, and the hall has only 32 places. A server
  with workstation cards draws about half the power of a GeForce server, and no lawyer writes about it.
- **The training:** a company that never trains in the hall stays below $10,000 a day with cheap cards.
- **The contracts:** a company that signs none stays above zero, but it never fills the hall.
- **The purchases:** the table shows what each one brings in a year, less its price. The hall is the same in both games.

| Purchase | 8 servers | 16 servers | 32 servers |
|---|---|---|---|
| UPS for each rack | $8,006 | $21,798 | $10,828 |
| Second line | -$1,806 | $450 | $30,496 |
| Generator | -$58 | $6,143 | $50,258 |
| Generator after the second line | -$1,896 | $2,267 | $21,037 |
| Water cooling | -$22,110 | -$14,645 | $39,788 |
| Night technician | -$1,997 | $722 | $1,361 |

### The internet of the garage

The human decided that the garage has an internet connection that the player manages. It
comes after the garage loop, so that the balance of the loop is known first.

- **The line limits the users.** Each user needs some upload speed, so a line carries only
  a number of users, also if the PCs can serve more. The users who pay are the smallest of
  three numbers: the demand, the PCs, and the line. The models program shows all three, and
  it says which one is the limit.
- **The player starts with a basic home line.** A better plan costs more each month. A change
  costs one payment for the technician, and it works on the next morning. A second line has
  its own fee, and it carries the users while the first one is out.
- **The fee is a cost of each hour,** as the electricity is. The finances and the daily profit
  hold it.
- **The provider has outages.** Users cannot reach the model during an outage. The mail of
  the provider says the real cause and time first, and then it can be funny. An outage comes
  from the seed of the game, so it is the same at each speed. It ends after some hours, and
  the first 30 days have none.
- **Compute rental and repairs need no fast line,** so an outage never stops all income.
- **The router has 2 free ports,** and each PC that serves needs one. A network switch from the
  store adds 8. With no free port, the paper at the rack says so.
- **An old save keeps its users.** It gets the smallest line that carries them, and the switch
  if it needs one, as a gift with one mail.
- **The office adds the real network:** switches, ports, and cables. A slow switch limits a
  training run on several machines. The player can see the bottleneck and correct it.

| Line | Users | Fee each month | Technician | Outages |
|---|---|---|---|---|
| Thimble Net, Home 10 | 100 | $20 | None | One in 40 days, 3 to 14 hours |
| Puddle Cable, Cable 18 | 180 | $60 | $80 | One in 50 days, 3 to 12 hours |
| Brookside Fiber, Fiber 30 | 300 | $130 | $250 | One in 60 days, 3 to 10 hours |
| Waterfall Business Line, Business 120 | 1,200 | $280 | $600 | One in 90 days, 2 to 6 hours |
| Teaspoon Mobile, Mobile 15 (second line) | 150 | $15 | $30 | None |

At its fair price, a model has 10 possible users for each point of its quality. A PC gives 10
percent of its memory bandwidth to its users, so a GTX 1060 serves 96 users of a model with 0.1
billion parameters. More users need more PCs, and a third PC that serves needs the switch.

The pacing test plays these numbers. The basic line is no limit before the second PC. A better
line pays from about day 45. Later, Fiber 30 with the mobile line and Business 120 are both good
answers: the first one is cheaper, and the second one carries more users.

## 5. Building a PC

The player opens a case, drags each part to its place, and connects the cables.

**Slots:** case, motherboard, processor, cooler, memory, graphics cards, storage,
power supply, case fans.

**Checks that use real rules:**

- The processor socket and the memory type match the motherboard.
- The card length and the cooler height fit in the case.
- The power supply has enough watts and enough connectors.
- The motherboard has enough PCIe slots and lanes.

**Bad builds fail for the real reason:**

| Mistake | Result |
|---|---|
| Power supply too small | The PC turns off under load |
| Not enough airflow | The card gets hot and slows down |
| Cheap power supply | A small chance of damage to other parts |
| Memory in one channel | Data preparation is slower |
| Forgot a power cable | No start, and a light shows where |

**Comfort features:** a compatibility filter, saved build templates, build many
copies, and an automatic builder. The automatic builder unlocks after five manual
builds, so building never becomes a chore.

**Condition:** used parts have hidden wear. The player can test a used part before
the purchase for a fee, clean dust, replace thermal paste, and sell old parts.

## 6. Parts

One data file for each type holds the parts. A part has a name, maker, launch date,
launch price, and its real specifications.

> The numbers below come from memory. Check each one against the page of its maker
> before it goes into a data file.

### Size of the catalog

| Type | Version 0.1 | Version 1.0 |
|---|---|---|
| Graphics cards and accelerators | 60 | 150 |
| Processors | 35 | 90 |
| Motherboards | 25 | 80 |
| Memory | 20 | 50 |
| Storage | 20 | 50 |
| Power supplies | 18 | 45 |
| Coolers | 15 | 40 |
| Cases | 12 | 35 |
| Fans | 8 | 20 |
| Servers and racks | 0 | 40 |
| Room, power, cooling, and network | 17 | 120 |
| **Total** | **230** | **720** |

Graphics cards include the versions of different board makers. Two versions of one
chip differ in length, fans, noise, power limit, and price, so the choice matters.

### Detail of each part

- **All parts:** name, maker, launch date, launch price, price curve, used price, watts,
  size, weight, warranty, failure rate, source page, and a short description.
- **Graphics card:** chip, memory size, type and bandwidth, speed at 32, 16 and 8 bits,
  length, slot width, power connectors, fans, noise, heat limit, software support.
- **Processor:** socket, cores, threads, base and boost clock, PCIe lanes, memory type,
  largest memory, built-in graphics.
- **Motherboard:** socket, chipset, form factor, memory slots, PCIe slots with the lanes
  of each, M.2 slots, fan headers, network speed.
- **Memory:** type, size, sticks, clock, latency, error correction.
- **Storage:** size, connection, read and write speed, write life.
- **Power supply:** watts, efficiency rating, connectors, modular cables, quality.
- **Cooler and fan:** sockets, height or radiator size, heat capacity, airflow, noise.
- **Case:** board sizes, card length, cooler height, fan and radiator places, airflow.

The shop shows the important values first. An "All details" view shows the rest, and a
comparison view puts four parts side by side.

A test checks each data file: no empty field, no impossible value, and a source page
for each real part.

### Rules for the values of a part

- **Launch date:** the first day of sale from the page or the news of the maker. If the
  maker gives no day, it is the first day on which archive.org holds the product page.
  A graphics card without its own day can have the launch day of its chip. A motherboard can
  have the launch day of its chipset.
- **Price:** a part from 2020 or later has its launch price in USD. An older part has a
  reasonable price for January 2020. A price does not change with time.
- **Source:** a person reads each specification on the page of the maker. A part with a
  specification that no page gives does not go in.
  If the maker refuses automated reading, a different public page is the source. The page
  of the Intel processors is Wikipedia.
- **Form of a board:** a board with the CEB form counts as EATX, because it is wider than ATX.
- **Speed of a card:** 32-bit TFLOPS at the boost clock.
  The RX 7000 cards have the number of the AMD page, which counts two operations at a time.
- **Efficiency of a card:** a game value, and one value for each family:

| Family | Efficiency |
|---|---|
| GTX 10 and GTX 16 | 0.30 |
| RTX 20 and T4 | 0.35 |
| RTX 30, RTX 40 and RTX 50 | 0.24 |
| RTX A, RTX Ada, and RTX PRO Blackwell (workstation) | 0.24 |
| RX 5000 | 0.25 |
| RX 6000 and Radeon PRO W6800 | 0.30 |
| RX 7000 and Radeon PRO W7000 | 0.18 |
| RX 9000 | 0.20 |
| Arc | 0.18 |
| A10, A40, L4, L40, L40S, and RTX PRO Blackwell (server) | 0.24 |
| Instinct MI100 and MI210 (server) | 0.30 |
| A100, A30, H100, and H200 (server) | 0.154 |

  From the RTX 30 and the RX 7000 on, the value is lower, because the makers count
  operations that a card seldom does at the same time.
  The RX 5000 cards have no units for matrix work, and their software is weak. The RX 9000
  cards count two operations at a time, but their matrix units are better than those of the
  RX 7000. The software of the Arc cards is young.
  A workstation card has the same chips as the RTX 30 and RTX 40 cards. The server cards
  with graphics chips also have these chips.
  The Instinct cards have the 32-bit matrix number of the AMD page, 46.1 TFLOPS for the
  MI100. Their software is less mature. Thus each one does about 60 percent of the work of
  an A100.
  The A100 has special units for training, so its speed is the number for these units
  (TF32), 156 TFLOPS. Its usual number, 19.5 TFLOPS, is less than the 24 TFLOPS of work that
  the card does in the game, and no efficiency is more than 1.
  The A30, the H100, and the H200 are chips of the same kind. They also use TF32 without
  sparsity. A page that gives the number with sparsity gives two times this number.
- **Server parts:** a server part is for the data center only. The shop of a company with
  no hall does not show it. A server case, a card with no fan, and each part with the field
  `server` are server parts.
- **Server cards:** a card with no fan of its own needs a case that blows air through it.
  Only a server case does this.
- **Power supplies:** a server case has places for one or two power supplies. Their watts add
  up. Each other case holds one.
- **Drives of a server:** the page of the two server cases gives no holder for a drive. Two
  drives lie on the bottom sheet.
- **Estimated prices:** the makers of server parts give few prices. These prices come from
  shops and from the news: each server card, each server board, the two server cases, each
  server memory, the server coolers, and the Cannon Pro 2500W. Also the workstation cards
  of NVIDIA and PNY, and the ASRock and Gigabyte boards, the
  cards of Gigabyte and of ASRock, the drives, the Fractal Design cases, the Noctua coolers,
  the be quiet! supplies, and the single memory sticks.
- **Parts with no new choice:** the game reads only the type, the size, and the number of
  sticks of a memory kit, and only the watts of a power supply. A second part with the same
  values is only a different price, so the catalog holds few of them.
- **Dates of server parts:** a server board has the launch day of its processor platform.
  The J12 cooler has the date of its specification sheet.

- **Start:** the shop shows the parts of the guide first until the player has a PC.
- **On sale:** the shop hides a part before its launch date. A mail tells the player about
  the new graphics cards on their first day.
- **Thick cards:** a card that covers the next card slot keeps that slot empty. A large
  board has three slots of room for each card, and a small board has two.

### Examples: graphics cards and accelerators

| Part | Memory | Speed, TFLOPS | Watts | Role |
|---|---|---|---|---|
| GTX 1060 6GB | 6 GB | 4.4 | 120 | First card, used |
| GTX 1080 Ti | 11 GB | 11.3 | 250 | Used bargain |
| RTX 2060 | 6 GB | 6.5 | 160 | New at the start |
| Tesla P40 | 24 GB | 11.8 | 250 | Cheap memory, needs a fan mod |
| RX 6800 XT | 16 GB | 20.7 | 300 | Good price, early software problems |
| RTX 3060 | 12 GB | 12.7 | 170 | The garage workhorse |
| RTX 3090 | 24 GB | 35.6 | 350 | First serious card |
| RTX 4090 | 24 GB | 82.6 | 450 | The breaker killer |
| RX 7900 XTX | 24 GB | 61.4 | 355 | Cheaper rival |
| RTX 5090 | 32 GB | 104.8 | 575 | Last consumer card |
| L40S | 48 GB | 91.6 | 350 | First server card |
| A100 80GB | 80 GB | 312 | 400 | Used by the late office |
| H100 SXM | 80 GB | 989 | 700 | The server hall standard |
| H200 | 141 GB | 989 | 700 | Large model serving |
| MI300X | 192 GB | 1,307 | 750 | Most memory in its time |

The accelerator rows use 16-bit speed, because that is how they train.

### Examples: other parts

- **Processors:** Ryzen 5 1600, 5 3600, 7 5800X, 9 5950X, 7 7800X3D, 9 7950X,
  Threadripper 3970X, Core i5-10400, i5-12400, i7-13700K, EPYC 7763, EPYC 9654,
  Xeon Platinum 8480+.
- **Motherboards:** one cheap, one middle, and one multi-card board for each socket.
- **Memory:** DDR4 and DDR5 kits from 8 GB to 128 GB, and server memory.
- **Storage:** a hard disk, a SATA SSD, NVMe drives, and a storage server.
- **Power supplies:** 450 W to 1,600 W, in three quality levels.
- **Cooling:** box cooler, tower cooler, 240 and 360 mm liquid coolers, fans.
- **Cases:** a small case, a normal case, a large case, and an open mining frame.

### Infrastructure

- **Power:** wall circuit, extension cord, breaker panel, UPS, power distribution
  unit, generator, transformer, solar roof, battery hall.
- **Cooling:** open door, desk fan, portable air conditioner, wall unit, room unit,
  liquid cooling loop, cooling tower.
- **Network:** home router, 1, 10, 100, and 400 Gb switches, InfiniBand switch,
  firewall, second internet line.
- **Room:** shelves, server racks, raised floor, fire system, cameras, locks.

### Names and trademarks

- Use names and specifications only. Use no logos, no box art, and no exact product
  drawings.
- Show a notice that no maker sponsors or approves the game.
- A second data file holds invented names. One setting changes all of them.

## 7. Models

### Choices before a training run

| Choice | Effect |
|---|---|
| Type | Chat, code, image, voice, video. Each has its own market |
| Size | 0.1 to 2,000 billion parameters. Larger is better and more expensive |
| Data | Amount, quality, subject, and legal risk |
| Length | Too short is weak. Too long on little data repeats itself |
| Precision | Lower precision saves memory and can lose quality |
| Method | From zero, fine-tune your model, or fine-tune an open model |
| Machines | More machines are faster, but the network sets the limit |

### The training simulation

- **Work** = 6 x parameters x tokens.
- **Time** = work / (total TFLOPS x efficiency). Efficiency comes from the card,
  the software, the heat, the data speed, and the network.
- **Memory to train** = about 19 GB for each billion parameters, across all cards.
- **Memory to serve** = 2 GB for each billion parameters at 16 bits, or 0.5 GB at
  4 bits, plus memory for each user.
- **Loss** falls with size and with data, and each doubling helps less.

Three parts of the PC limit the work of its cards:

- **Processor:** each core prepares the data for 1.25 TFLOPS in training. A card for a server reads the text directly
  from the drives, so it asks for 20 cores at most. The speed for
  training and rental is the smaller of the speed of the cards and the speed that the cores
  feed. It does not change the number of users of a server.
- **Memory of the PC:** each GB of card memory that a model uses needs 2 GB in the PC. The
  memory for training and serving is the smaller of all card memory and half of all PC
  memory. A kit of 16 GB holds a model that uses up to 8 GB on the cards.
- **Drives:** the system needs 60 GB, and each billion tokens needs 20 GB. The drives must
  hold the full training text before a run starts.

More of a part than the PC needs gives nothing, and the game says so. A customer with a
repair asks only for the cards.

The real formula gives good game times with one day as 10 seconds:

| Run | Hardware | Game time | Real time at 1x |
|---|---|---|---|
| 0.1 billion parameters, 2 billion tokens | One GTX 1060 | 10.5 days | 1.8 minutes |
| 1 billion, 20 billion tokens | One RTX 4090 | 42 days | 7 minutes |
| 7 billion, 140 billion tokens | 64 H100 | 2.7 days | 27 seconds |
| 70 billion, 1,400 billion tokens | 1,024 H100 | 17 days | 2.8 minutes |

These rows use 30 percent efficiency for the GTX 1060 and 40 percent for the rest.

### During a run

The player sees a live loss curve. A run can meet a loss spike, a dead card, a full
disk, or a power cut. A checkpoint limits the damage, but each one costs time.

### After a run

- Five scores: knowledge, reasoning, code, safety, and speed.
- A public benchmark score that the player can cheat. Test questions in the training
  data raise the score, and then the customers find the real quality.
- A model card with a name, logo, color, and personality that the player chooses.
- **Talk to it.** Written lines match the scores, so a weak model answers nonsense.
  A real tiny model can replace these lines in a later version.

### Data

| Source | Price | Quality | Risk |
|---|---|---|---|
| Public domain books | Free | Good, old language | None |
| Open web crawl | Low | Mixed, needs cleaning | Medium |
| Forum dump | Low | Strong opinions | Medium |
| Licensed news and books | High | Very good | None |
| Human experts | Very high | Best | None |
| User conversations | Free | Good | Privacy, trust |
| Output of a rival model | Low | Good at first | Lawsuit |
| Output of your own model | Free | Falls with each copy | Model collapse |

### What the models do now

- **The recipe** has two pages on the training paper, after the first model. `Recipe` is the type, up to three sources
  with the same part, 16 or 8 bits, the start, and the test questions. A chat model from zero with the open web crawl and
  16 bits has exactly the quality of the formula above.
- **The sources** are in `data/sources.json`: the price, the quality of the text, the risk, the limit, and the points for
  each score. The books have only 12 billion tokens. The talks of the users need 20 users.
- **8 bits** need 60 percent of the training memory, and the model loses 3 points.
- **A fine-tune** has the size of its first model and a tenth of its text. It adds 9 points to one score, times the
  quality of the text, and takes 1 point from each other one. The next one on the same model adds half. From day 90,
  the open model of a rival can be the start, with 75 percent of the quality of the one that they sell.
- **The scores** come from the quality of the run and from the points of the sources. The speed comes from the size.
  The quality for the money is their mean, with different parts for each type.
- **The types:** a code model needs an older model with a quality of 40. Images and voices need the office, and a video needs
  the hall. Each type has its own customers, fair price, and work for each user. One model of each type can be on
  sale beside the chat, on its own PCs. All of them share the internet line.
- **The public test** is the mean of knowledge, reasoning, and code. A good result gives fame, one time for each model.
  The test questions in the text add 16 points to the test only. The users find this after 20 to 60 days, and it
  costs 25 points of trust.
- **The court** looks each month at a model on sale with a quality of 45 or more. The chance is 5 percent times the risk of
  its text. A case costs 4 days of income and 6 points of trust, and each model has one case at most.
- **The card** has 8 logos, 8 colors, and 6 personalities. It changes the talk, and never the money. In the talk, the
  score that fits the question decides how good the answer is.

## 8. Money

### Income

| Product | Payment | Good side | Bad side |
|---|---|---|---|
| Free plan | None | Fame and new users | Uses your cards |
| Subscription | Fixed each month | Steady $/s | Heavy users cost money |
| API | For each million tokens | Grows with use | Customers change quickly |
| Company contract | Large, fixed | Predictable | Penalties for downtime |
| Compute rental | For each GPU hour | Easy early money | No fame |
| Open release | None | Trust, employees, fame | Rivals use it |
| Government work | Very large | Safe income | Public reaction |

The player sets each price, each usage limit, and the speed for each plan.

A company pays for the quality of the model that serves, and never for less than the contract asks.
Up to quality 60, it pays 0.8 x the fair price x (quality / 40)^3 for each user and month. Above
60, each 10 points more multiply the pay by 2.5, because a better model needs more cards for each
user. It pays for a better model only up to 60, or up to 5 points above the quality that it asks for. The
reason: a company that wants a small bot does not pay for a professor, and without this limit one good model made
each old contract rich. A penalty is three times the pay for the quality that the contract asks for.

### Costs

Parts, electricity, rent, internet, wages, data, repairs, legal cases, tax, loans.
Electricity prices change by hour and by season.

### Users

- Six groups: students, hobby users, programmers, writers, small companies, and
  large companies. Each group values quality, price, trust, and fame differently. Speed comes later.
- Users arrive through fame, articles, and other users. They leave because of slow
  answers, downtime, a better rival, or lost trust.
- Demand has a daily wave, so the evening peak finds the weak point.

### Investors and debt

- Loans, a friend, angel investors, venture rounds, and a stock market launch.
- Each investor takes shares and sets a goal. Below 50 percent, the board can remove
  you.
- Zero cash starts a 30-day rescue: sell parts, take a loan, or sell the company.

What the investors do now (`sim/investors.gd`, `data/investors.json`, the program Shares):

- **An investor writes when the profit is large enough** for its place: an aunt in the garage, an angel and a seed
  fund in the office, and two large funds in the hall. One offer is open at a time, for 21 days, with a fixed sum.
- **The worth of the company** is the cash, less the debt, plus the resale of the parts, plus 150 days of profit.
- **New shares make the part of each older owner smaller.** The money is `capital` and no income.
- **Each month, the other owners get their part of a half of the profit.** This is `shares` in the ledger, and
  `daily_profit` does not count it.
- **Each investor wants one thing until a date:** a profit, a quality, or a trust. The first missed date gives 60
  more days and costs trust. After the second one, the board votes if the player owns less than a half.
- **The player can buy a part back** for 1.25 times its worth.
- **Each investor helps a little,** for example with more users. This is an effect of the area.

What the rescue does now (`sim/rescue.gd`): each hour below zero takes one of 720 hours, and each hour above zero
gives one back. A letter comes after one day. A hard investor then offers to pay the debt for a large part. With no
hour left, a company that is only a garage gets help from the mother of the player, one time. Each other one closes.

## 9. Research and people

**Five research branches:** hardware, training, serving, data, and safety.
Examples: mixed precision, multi-card training, quantization, batching, mixture of
experts, reasoning models, data cleaning, liquid cooling, red-team tests.

**Employees from stage 3:** technician, researcher, data engineer, sales, support,
lawyer, and security. Each has a skill, a wage, a mood, and one trait. A technician
replaces failed parts automatically. A rival can hire your best researcher.

**Automation:** each routine task becomes automatic after the player has done it by
hand. New work replaces it, so the player always has something to build.

### What the research and the people do now

- **The research** starts in the office. `data/research.json` has five branches (training, serving, data, models,
  machines) of five steps. The steps of a branch cost 10, 20, 40, 80, and 160 points, and the last one needs the hall.
- **The points** come from the researcher, 0.5 a day for each point of the skill, and from each model that is better than all
  before it, one point for each point of quality. They wait until the player selects a step.
- **A step** changes a value of `GameState.EFFECTS`, or it opens a rule: better copies of text, red-team tests, careful
  fine-tunes, and two builds for the training paper. All steps together change no value by more than two times.
- **The builds:** "Experts" needs 1.4 times the memory and 0.55 of the work for each user. "Thinking" needs 1.7 times the
  work and has better reasoning. Only a run from zero has a build.
- **Eight jobs.** The technician, the salesperson, and the night technician work as before. A researcher, a data engineer, a
  support person, a lawyer, and a security person have a skill from 1 to 5. Each one changes one part of the company for each point.
- **Three people** want each job. The player reads their letters and hires one. Each person has one trait: calm,
  proud, loyal, modest, or a fast learner.
- **The skill** grows by one point in 150 days, or 75 for a fast learner. The usual wage grows with it, but the
  wage does not change on its own.
- **The mood** goes a tenth of the way to its goal each day. The goal is 70, plus or minus the wage, the trust in the
  company, and too much work. The program People shows each reason. A bad mood takes up to 60 percent of the work.
- **Below a mood of 30**, a person warns the player and leaves after 10 days, if the mood does not go above 40.
- **A rival** can make an offer each 30 days to a person with a skill of 3 or more, with a chance of 20 percent. The player has 5
  days to pay the same. With no answer, only a person with a mood of 80 or more stays.
- **The tasks:** after ten times by hand, the technician resets a breaker and stops the newest work that is too much for it, and the
  salesperson sets the fair price each morning.
- **A company with no new people and no research** has exactly the numbers of the game before them.
- **Call:** the security job comes with the events, because it has nothing to do before them.

## 10. Rivals

**Call:** the game uses invented AI companies only. Real hardware names are useful detail, but
real AI companies as characters would add legal risk and date quickly.

| Company | Character | Method | Running joke |
|---|---|---|---|
| Everdawn | The famous leader | Large models, high prices, big launches | Announces superintelligence each quarter |
| Lantern Research | The careful one | Slow, safe, wins company contracts | Publishes a 90-page warning about its own product |
| Omnivast | The giant | Endless money, copies your products | Puts AI in things that do not need it |
| Openfield | The idealists | Free models that lower all prices | Becomes less open with each release |
| Quickdraw | The reckless one | Ships early, cheats on benchmarks | Scores 104 percent on a test |
| Garage 2 | Your old friend | Starts when you do and grows beside you | Still has your screwdriver |

Search for each name before release, because a real company can have it.

**Rival behaviour:**

- Rivals use the same formulas for training, money, and users. They do not cheat.
- Each has a cash balance, computing power, a plan, and a level of risk.
- They release models, change prices, hire people, sue, partner, and go bankrupt.
- The player can spy, partner, buy a rival, or sell to one.
- Difficulty changes their starting money and skill, not the rules.

Garage 2 carries the story. The friend can become a partner, a rival, or a warning.

### What the rivals do now

- **One decision each week.** A company sells, pays, buys cards, and ends a training run with the formulas of the
  player. `data/rivals.json` has the money, the cards, and the risk of each one. All luck comes from the seed.
- **A company can close.** It closes after six weeks with no money. In six test games, only Quickdraw closed,
  because it buys on credit. The richest company buys the cards of a closed one. Garage 2 never closes, and
  it waits when it is more than 4 points in front of the player.
- **The power of its town** limits each company: 1,500 TFLOPS on the first day. This number grows by a quarter each year,
  because new cards need less power. The best rival has a quality of about 78 in 2023. A full hall with one large
  training run can go past it.
- **The usual quality** is the mean of the open companies. A model near it has the usual users. In 2020, 32
  points below it is still usual. This number falls to 12 in 540 days. Each point after that takes 2.5 percent of
  the users, up to 40 percent. More than 12 points above it brings 2.5 percent for each point, up to 50 percent.
- **Against the player:** nothing before day 120. After it, a chance of 40 percent every four weeks for one thing.
  Openfield starts a price war (a fair price is 8 percent lower for 21 days). Omnivast copies the product (8 percent
  fewer users for 30 days). A company with a closed model sends a lawyer when the player has a quality of 45.
- **A letter of a lawyer** costs three days of profit. With no payment in 7 days, a judge decides. The player wins 55
  percent of the cases and gets 5 points of trust. A lost case costs two times the price and 5 points of trust.
- **For the player:** a report about a company for 60 days, one partnership of 90 days at a time with one effect for
  each company, a free plan, and an old model that everybody can load. The rivals learn from such a model.
- **Fame and trust** go from 0 to 100, and a new company has 10 and 60. With fame 100, new users come 50
  percent faster. A company with the usual fame, trust, and quality has exactly the users of a game with no rivals.
- **Users talk.** Without news, the fame goes to 10 for a company with up to 500 users, and to 30 more for each ten times
  as many, up to 60. The free plan, the public test, open models, and events give the rest.
- **The program Rivals** comes with the first dollar. It has the companies, the six groups of users, and the name of
  the player with the reason of each change.
- **An old save** gets companies that are as old as its game.
- **Call:** a player cannot buy a rival or sell to one before the investors come.

## 11. Events

- **Hardware:** a dead fan, a tripped breaker, a leaking pipe, a bad batch of cards.
- **Market:** the graphics card shortage of 2021, a price crash, a new launch.
- **World:** a heat wave, a storm, a power price jump, a new AI law.
- **Company:** a viral post, a leak, a lawsuit, a strike, an attack, an audit.
- **Funny:** a mouse in the case, your mother needs the garage, a user marries the
  chatbot.

An event has a cause when possible. Dust causes a dead fan, and bad data causes a
lawsuit. An incident report shows the chain of causes after each large failure.

### What the events do now

- **The file** `data/events.json` has 42 events of the five kinds. Each one has its needs (users, PCs, a place, a season, a
  date), a cause, and one to three answers. `EventBook` reads it, and an entry with a wrong value is not in the game.
- **The time:** no event comes in the first 12 days. After an event, the garage is quiet for 10 days, the office for 7, and
  the hall for 5. Then each day has a chance of 20 percent. The same event does not come again in 120 days.
- **A cause** makes its event three times as probable, and the player reads it: dust, a hot room, used parts, fame, low
  trust, or text from a source that nobody asked.
- **An answer** can cost money, change the trust, the fame, and the users, stop the line for some hours, and change values of
  `GameState.EFFECTS` for some days. The last answer is always free, and it counts after 72 hours with no answer.
  An event with one answer only happens.
- **A price** is the larger one of a fixed sum and the profit of some hours, so it counts in each stage. A loss takes
  half of the cash or less.
- **The Logbook** is a program with the events, the effects of now, and the incident reports. A report has three to five
  lines: what happened, why, and what helps.
- **The luck** comes from the seed of the game and the day, so the same game has the same events.

### The dust, the prices, and the used parts

- **Dust** comes slowly: a garage is full after 150 days, an office after 220, and a hall after 300. A hot room is faster.
  More than 20 percent makes the room up to 6 degrees warmer, and parts die up to two times as often. Compressed
  air costs $8, $35, or $140. A technician learns it from the player.
- **Electricity** has one price in the garage. A company with an office pays 20 percent more at 18:00 and 20 percent less at
  06:00, and 8 percent more in the winter. The mean of a year is the usual price.
- **Parts** lose 10 percent of their price each year after the first one, down to a half. Graphics cards are rare from
  September 2020 to June 2022, with 45 percent more at the top. Memory and drives are rare from September 2025, with 50
  percent more. Cards for data centers keep their price.
- **Used parts** come from four sellers in adverts that end. They cost 25 to 78 percent of the new price. A part with many
  hours dies sooner, and 5 to 30 percent of them die in the first weeks. A test shows which ones. One seller takes a
  part back for 14 days.

## 12. Progress and endings

- **Campaign:** the five stages with goals and the story of Garage 2.
- **Sandbox:** all parts, chosen money, chosen year, optional faults.
- **Challenges:** no consumer cards, one circuit only, all solar, a budget of 500
  dollars, start in the shortage.
- **Achievements:** about 40. Examples: "It runs hot", "First dollar", "Trained on
  the test set", "The garage PC still works".

**Endings:** market leader, public company, sale to Omnivast, free open lab, safe
superintelligence, unsafe superintelligence, or a return to the garage by choice.

### The kinds of a new game

The page for a new game asks for one of three kinds (`sim/game_setup.gd`, `ui/front/new_game_page.gd`). The area
`rules` (`sim/house_rules.gd`) keeps the selection in the save and applies it.

- **The story** has three worlds. The kind one has users that grow faster, cheaper power, and fewer faults. The unkind
  one has the opposite.
- **The free game** has a year from 2020 to 2025, cash from $850 to $10,000,000, the rooms, and parts that never die.
  It has no letters from Robin. The rivals and the world live through the years before the start.
- **A challenge** has its own start, one rule, and a daily profit to reach before a date. The program Goals shows both.
  The newspaper has a page for a win and for a loss, and the company can go on after each one.

| Challenge | Start | Goal for each day | Rule |
|---|---|---|---|
| One circuit | January 2020, $850 | $300 in 365 days | No second circuit and no office |
| Small budget | January 2020, $600 | $300 in 300 days | None |
| Only the sun | March 2020, $850 | $400 in 365 days | The price of the power follows the sun of each month |
| Empty shelf | February 2021, $1,000 | $300 in 365 days | None. The shortage is the rule |
| Serious cards | December 2021, $3,000 | $300 in 365 days | No cards for players |

### The records

- **A record is an achievement.** There are 51 (`sim/records.gd`). An event gives some of them at once, and a look at
  the state on each midnight gives the others. No record gives money.
- **The file `records.json`** beside the saves keeps the records of all games with their dates
  (`sim/record_store.gd`), so a record stays when a game goes away.
- **The page Records** is on the door and on the clipboard. It shows each record and what it needs.
- **A free game gives none.** A challenge and each world of the story give all of them.

### What the story does now

- **The question of Robin** (`sim/story.gd`): the last mail of the first year has a key for each of three answers.
  Robin takes the desk at Omnivast, stays across the street, or joins the company with a part of 10 percent. With no
  answer in 30 days, Robin stays. Each way has five more letters and one small effect.
- **The program Future** comes with the hall and shows each way and its checks (`sim/endings.gd`). The player
  chooses the end, so no end comes as a surprise.

| End | Needs | After it |
|---|---|---|
| The best model | The best true quality of all companies for 30 days, fame 70, $10,000 a day | The player can continue |
| The stock market | $8,000 a day, fame 50, trust 55, a half of the company | The player can continue |
| The open lab | 3 open models, trust 75, $3,000 a day | The player can continue |
| Sell to Omnivast | $4,000 a day | The game ends |
| The last run | Quality 65, two steps of the research, 20 days of profit or $150,000, then 90 days | Safe: the player can continue. Unsafe: the game ends |
| Back to the garage | $50,000 and no debt | The game ends |

- **The last run is safe** with the red-team tests and a trust of 70 on its last day. The program says so before the start.
- **Two bad ends** come with no choice: the board votes, or the rescue has no hour left.
- **The page of an end** is the front page of The Street Gazette (`ui/front/ending_page.gd`), with a photo of the room
  of the player, the numbers of the company, and a line of Robin that follows the answer. The time stands behind it.

## 13. Screens

1. **Room:** the side view with machines, cables, heat, and people.
2. **Workbench:** the cutaway of one machine.
3. **Shop:** new parts, used parts, filters, comparison, delivery time.
4. **Training:** the choices, the live loss curve, the queue.
5. **Models:** scores, versions, chat, release.
6. **Business:** prices, users, income, costs, contracts.
7. **Blueprint** from stage 3: power, cooling, and network as connected nodes. It is a program on the work
   computer that comes with the hall. Each box shows what it does now, what stops when it fails, and the way to
   the program that changes it (`ui/scenes/computer/apps/blueprint_plan.gd`).
8. **Research, people, rivals, news, and statistics.**

The top bar always shows cash, $/s, power use, date, and speed. The labels in the rack show
the temperature of each PC.

### Four scenes from version 0.2

The human decided this structure. Each main part of the game is a place with its own
look, and not a menu. It replaces the screens of version 0.1. The simulation, the saves,
and the part drawings stay.

| Scene | Look | What the player does there |
|---|---|---|
| Work computer | The desktop of a parody operating system, with windows and apps | Shop, inventory, finances, models, prices, chat, mail, news of the rivals, store, settings of the display |
| Workshop | A blueprint on blue paper, seen from above | Assemble, take apart, and test a PC |
| Rack | A close view of the machines, with labels and small displays | Read the state, heat, and job of each PC, start a training, serve a model, sell a PC |
| Garage | The full room, when the player leans back from the desk | See the progress, reset the breaker |

- **The game starts at the work computer.** It is the main scene.
- **The computer uses the same circuit.** A breaker trip turns the screen black. The
  player goes to the garage and resets the breaker.
- **An empty place on the blueprint is a white line drawing.** A part that the player
  places becomes the drawing in full color.
- **The test bench** turns a PC on before it goes to the rack. A weak power supply or a
  hot card fails there, and the player loses no training run.
- **The desktop grows with the company:** one old monitor, a second monitor, a wall.
- **The way between scenes is fast.** One key opens each scene: Q, W, E, and R. A short
  camera move joins them, and a setting turns it off. It never delays a command.
- **Cash, $/s, power, time, and alerts show in each scene.** Each scene can draw them in
  its own style, at the same place.

### The work computer: Shutters 99

The human decided that it feels like an old Windows PC from about 1998 to 2003: gray
bevels, a task bar, small icons, message boxes, and a screen saver. The system has the
name Shutters 99, and its own logo, icons, and sounds. It copies no logo, icon, sound, or
wallpaper of Microsoft.

The player can change its look for a reasonable amount of money.

| Kind | Examples | Price | Effect |
|---|---|---|---|
| Look | Wallpapers, color schemes, cursors, screen savers. Later: sounds | $0 to $40 | None |
| Desk item | Second monitor, loud keyboard, chair, coffee machine, desk plant | $60 to $400 | One small buff |
| Program | Sell-O-Matic, Power Manager, Newsletter Wizard. Later: a price tracker | $70 to $120 | One small buff |
| Joke program | "Download More Memory 2.0", a registry polish, a toolbar that nobody wants | $1 to $9 | None, or a very small bad one |

Rules for the buffs:

- **A look never has a buff.** Thus each player can use the look that they like.
- One buff is 1 to 3 percent. All buffs on one value together are 10 percent or less.
- A buff changes one clear value, and the tooltip of that value shows it. Examples: an
  idle PC draws less power, a part sells for a little more, users arrive a little faster.
- Some items give comfort and not a number. A second monitor holds one more open window.
  Later, the price tracker shows when a part becomes cheaper.
- An item shows on the desk or on the screen, so the player sees each purchase.
- The first cheap items are possible in the first hour. No item is necessary to win.
- A color scheme in red and yellow is a small greeting to HotDogStand.
- High Contrast is free, because reading must not cost money.

How the system works:

- **Programs:** the shop for parts, the inventory, the finances, the models, the chat, the
  mail, the news, the store, the internet, and the settings of the display. A program from the store gets
  its own icon.
- **Two windows show at the same time.** With the second monitor, three show. One more
  window puts the oldest one on the task bar.
- **The store shows a look on the desktop before the player pays.** The preview ends when
  the player goes away or when the breaker trips, and a save never has it.
- **The mail** tells the story of Garage 2, and it holds the bills and the receipts. The
  icon has the number of new mails.
- **The news** has one new item each 3 days. The seed of the game selects it. It also tells what a rival really did,
  and a company that is closed announces nothing more.
- **A breaker trip loses nothing.** The windows, a price that is not finished, and an open
  question are the same after the reset.
- **The Begin menu shows one tip,** a different one each time.

The human approved one picture of each scene: `docs/art/scene-*.png`. The pictures are the
target, with three corrections: the machines go dark in a breaker trip, all numbers come
from the simulation, and the shadow of a part in the hand touches the part.

### The 3D scenes

The human wants a realistic look, because the 2D look of the garage still looks generic. A
test with one corner of the garage showed that 3D gives it, and the human approved the
change. This part replaces the 2D art of the garage, the rack, and the workshop.

- The garage, the rack, and the workshop are 3D scenes with a static camera. The camera has no
  sway: it moves only when the player goes to a different place.
- The gameplay stays 2D. The player clicks things, and does not walk or turn the camera.
- Shutters 99 stays 2D. In the garage it shows on the screen of a 3D monitor.
- The labels, the plates, and the bar stay 2D, so that text is always sharp.
- Models and textures have the license CC0, or they are our own work. A list names the
  source of each one.
- The code still builds each PC part from its real specifications, now in 3D.
- The garage comes first. If it cannot run at 60 frames each second, the change stops there.

### Through the eyes of a person

The human wants a view that looks like it comes from the eyes of a person. One rule decides
each question: **if a person who stands there cannot see it, it is not on the screen.**

- The camera is at the height of the eyes. It turns to the PC, leans in at the rack, and
  looks down at the workbench.
- No bar, plate, tag, or key floats in the picture. The name of a PC is on real tape on the
  shelf. Its lights and its fans show its state, and hot air moves above a hot PC.
- The time is on a clock on the wall. A hint is a handwritten note on the monitor.
- The text on a paper looks written on that paper. It lies in the plane of the paper, it has the
  light of the room, and no tape and no clip covers it.
- The things on the workbench turn with the room when the player comes and goes.
- The PC and the parts stay on the workbench when the player goes away. The garage and the rack show
  them.
- A breaker trip has no card. The lights go out, and a red light shows on the breaker box.
- The router hangs on the wall above the window. One light is steady while the line works, and a
  different one blinks at a different place during an outage. A cable goes to each PC that serves.
- Three exceptions keep the game playable. A small, plain label shows the name and the state
  of the thing under the pointer. A small sign shows a new speed and fades, and stays during
  a pause. A, W, S, and D show faintly until the player used each one.
- Shutters 99 keeps its flat look, because a real screen shows it. The glass has a weak
  reflection and a dark edge, and the text stays sharp.

### The garage is the menu

The human decided this structure. It replaces the bar at the top, the line at the bottom,
and the keys Q, W, E, and R. Where an older part of this document says that the bar shows
in each scene, this part is correct.

- **Moving:** the player stands in the garage. A goes to the PC on the left, W to the rack
  straight ahead, and D to the workshop on the right. S or Escape goes back to the garage.
  A click on the object does the same. A, W, and D also work from each other place.
- **A short camera move joins the places.** It never delays a command, and the setting for
  less motion turns it off.
- **Typing is safe:** a key does not move the player while a text field has the focus.
- **The PC:** the monitor fills most of the view, and Shutters 99 runs on its screen. The
  edge of the monitor and a part of the desk stay visible.
- **The numbers of the business show only on the PC:** cash, $/s, power, and date.
- **Time works in each place:** Space pauses, and the number keys set the speed. A small
  sign shows the new speed for a moment. It stays while the game is paused.
- **The room gives the warnings:** a red light on the breaker box near the limit, red lights
  on hot PCs, a clock on the wall, and a light on the monitor for new mail or a model that
  is ready. A warning never uses only a color.
- **A place shows the numbers that a decision there needs.** The rack shows what each PC
  earns, and the workshop shows the watts and the test. The player buys only on the PC.
- **The guide and the goal are one sticky note on the monitor.** The human decided that it is
  a real object: a paper model with the text on it, stuck flat on the frame of the monitor.
  The player reads and clicks it at the PC. From the garage it is only a small yellow paper
  on the monitor, and no note floats in the view. The rack and the workshop have no note.

### The menus

The human approved this idea.

- **The title is the closed door of the garage at night.** The name is painted on it, light
  comes from below it, and the choices are on a sheet of paper on the door. The light grows
  with the number of PCs in the last save.
- **Continue rolls the door up, and the player walks in.** This also hides the loading. The save
  loads first, and only then the door moves. If the load fails, the door stays closed and a page
  says why. In front of the door, the time does not run and no key of the game works.
- **The way out starts in the middle of the garage.** From the PC, the rack, or the workshop, the
  player first turns to the garage. The straight way goes through the closing door.
- **The menu in the game is a clipboard** in the hand of the player, with the room behind it
  out of focus. The options and the credits are pages on the same clipboard. `ui/front/menu_board.gd`
  has the pages, and `ui/front/option_pages.gd` has a line for each setting.
- **Nothing goes away without a question.** A question comes before a delete, before a new game in
  the place of an old one, before a load that loses progress, and before an end with no save. The
  answer no has the keyboard first. The button of the window asks the same question as Quit.
- **A picture is ready only after the engine drew a frame.** The engine draws nothing while the
  window changes to the full screen, while it is minimized, and while a different window covers
  it. Each owner of a viewport uses `ui/world/drawn_frame.gd` for its steps, and it does not count
  the turns of `_process`. A move of the camera or of the door also stands in this time.
- **The interface has three materials:** paper, Shutters 99, and the small plain label under
  the pointer. Nothing else.
- There are five save slots. Each one is a folder, and the list reads it with no full load. The
  save of a version with no slots becomes slot 1, and the old files stay where they are. A
  damaged slot, or one from a newer version, shows its reason, and no new game takes its place.
- `ui/front/game_front.gd` has the commands of the title and of the menu. A page of the options
  uses only `GameSettings`, `KeyMap`, and `DisplayTrial`.
- The order of work is the workshop, the rack, and then the menus.

Order of work: the new parts, the shared bar and the way between scenes, the garage, the
rack, the workshop, and then the work computer. The game stays playable after each one.

## 14. Graphics and sound

The game must look finished in version 0.1. A small game that looks complete is
better than a large game that looks like a prototype.

### Style

- Clean 2D vector art with dark rooms and strong light from the machines. It stays
  sharp on each screen size.
- One palette, one icon set, one type family, and one set of spacing rules for all
  screens. Write these rules before the first screen.
- Each stage has its own color and light. Day, night, and weather show through the
  window.

### Parts

- The game draws each part from its data: length, fans, slots, connectors, and color.
  Thus 230 parts look different, and a new part needs no new picture.
- Shapes are original. They do not copy the product design of a maker.
- About 20 famous parts get extra hand-made detail.

### Life

- Fans turn at their real speed. Lights show the load. Hot air moves. Dust collects.
  Cables hang and swing.
- The garage changes with success: posters, a sofa, a better lamp, a cat.
- A part clicks into its slot with a small bounce, a sound, and a spark of light.
- The first start of a new PC is a moment: the fans turn, the lights come on in order,
  and the screen glows on the wall.
- Money, charts, and panels move smoothly and never jump.
- Views for heat, power, and network color the room.

### Art overhaul in version 0.2

The human wants a sharper look that does not look like generic AI art. The icons are good.
The first part drawings are good too, but they do not fit the new style, so version 0.2
draws each part again:

- Flat inks, hard shadows, and the line weights of the scenes. A part keeps its own colors,
  so it is still the thing that the eye finds first.
- The drawing still comes from the specifications.
- **An installed part looks different from a free part.** Free memory shows its flat side.
  Installed memory shows its thin top edge, so that a board with four slots shows four
  sticks. The same view is correct in the workshop, the rack, and the garage.
- The picture shows the true number of slots and sticks, for boards with 2, 4, or 8 slots.
- The human approved the new parts: `docs/art/parts-*.png`.

Remove these things:

- Soft glow and blurred light on each object. Light has a hard edge and a reason.
- Smooth gradients on each surface. Use flat color and a few clear shadow shapes.
- The same round panel with an amber outline on each screen.
- Perfect, equal, clean objects. Bricks, tools, and boxes need wear and differences.
- A room where each object has the same detail. Choose what the eye sees first.

The human chose this mix from three test pictures. The two pictures are in `docs/art/`.

| Scene | Style | Picture |
|---|---|---|
| Garage and rack | C, labels on metal: a dark room in flat inks. The interface is made of plates, tags, receipts, chart paper, tape, and keys | `draft-c-labels-on-metal.png` |
| Workshop | B, printed page: blue and cream, callouts, and part numbers. A part that the player places keeps its full color | `draft-b-printed-page.png` |
| Work computer | An old Windows PC, on a monitor that stands on the desk of style C | |

All scenes use the same type, the same line weights, and the same yellow. Long lists use
flat, simple rows, so that they are fast to read.

### Sound

- Each fan adds to the hum, so the player hears the garage grow. A breaker makes a
  loud click, and then there is silence.
- Calm electronic music adds layers as the $/s rises.
  The pad always plays. The bass comes in at $0.50 each second, the keys at $2, and the drums
  at $5, as the status bar shows it at 1x. A layer goes out below 60 percent of its limit.
- After a trip, no music and no fan plays until the player resets the breaker.
- An effect never repeats faster at a high speed. The income of a day makes one sound, and
  not more than one each 2.5 seconds.
- `ui/sound/game_sound.gd` owns all sound.

### The meaning of polished

1. No default Godot control, font, or icon shows anywhere.
2. Each button has a normal, hover, pressed, focus, and disabled look, and a sound.
3. Each number has a tooltip that shows how the game calculates it.
4. Each empty screen says what to do next.
5. The interface works from 1280 x 720 to 4K, and at each interface scale.
6. The game has a real title screen, icon, loading screen, and credits.
7. The game holds 60 frames each second at each speed.
8. A person who never saw the game builds a first PC with no help.

## 15. Settings

- **Video:** window mode, resolution, vertical sync, frame limit, interface scale from
  75 to 200 percent, effects, light quality.
- **The usual mode is a borderless full screen.** The settings file of an older version gets it one
  time. `ui/front/game_window.gd` gives a window a good size and place, and the settings follow
  the button and the key of the system. A download opens in the right mode at once: the game writes
  the mode to `user://window.cfg`, and the engine reads this file before it makes the window. A
  start from the source opens a window first, and `--resolution` keeps it.
- **Sound:** all sound, music, effects, machines, and mute when in the background.
- **The size of the interface** has a largest value at each place, because some texts stand on
  things of the room. The rack has 125 percent, the clipboard has 110, and the PC and the workshop have 100.
- **Game:** automatic pause on an event, auto-save time, the unit for temperature (`sim/units.gd`), the profit of
  one second or of one day on the task bar, tutorial hints, invented part names. The player selects the difficulty
  with a new game, and it does not change later.
- **Invented part names** (`sim/part_names.gd`, `data/text/invented_names.json`) change what the player reads. The
  rules and the saves always use the real names, so the setting can change at each moment.
- **There is no setting for the currency.** The story is in one country, and many texts have a price in dollars.
- **Controls:** all keys can change. There is no mouse sensitivity, because the mouse moves no camera. Controller
  support comes later.
- **Accessibility:** lights for color-blind players (`ui/theme/lamp_look.gd`), large text, less motion, no flashes,
  click to place instead of drag, captions for important sounds (`ui/sound/sound_caption.gd`).
- **Language:** English first, and all text in translation files. Albanian second.
- **Privacy:** no telemetry and no network use.

## 16. Technical design

- **Simulation:** plain typed scripts with no scene and no node. A step of one game hour
  changes the state. At 100x this is 240 steps each second. The screens only read it and send commands.
- **State and areas:** `sim/game_state.gd` keeps the shared values, the signals, and the order of the hour
  step. The rules of each area are static functions in a file of its own, such as `sim/contract_rules.gd`, and
  they get the state as their first argument. The screens send each command to `GameState`, which gives it to
  the file of the area. `sim/game_save.gd` writes and reads the save.
- **Same seed, same result:** all random events come from one saved seed. This makes
  tests and bug reports exact.
- **Data files:** parts, events, rivals, research, and text are data, not code.
- **Mods:** a folder can add or change data files. `DataFiles` reads each file of `data` and puts the changes of the
  mods in it, so no other script opens these files. `docs/mods.md` is the guide for a player.
- **Saves:** a versioned file each 30 seconds and at each important event, one backup, and a
  safe write that cannot destroy the last good save. The last save of each older version
  of the file stays too.
- **Tests:** the simulation runs without a window. One test plays a simple strategy for
  one year to check that the game does not stop or explode in value. A second group of
  tests plays the interface with real keys and clicks.
- **Target:** 60 frames each second on a laptop with integrated graphics.
- **Releases:** GitHub Actions builds all three systems for each tag.

### Steps to add an area

An area that comes later keeps its own data in a class that extends `GameArea`. The area gets the state in each
call and does not keep it, because two objects that hold each other are never freed.

1. Write the class in `sim/`, and add one new object of it to the list in `GameArea.all`. `GameState.areas` then
   has it in each new game and in each save that the game loads.
2. Write `step`. It runs one time in each hour, after the contracts and the API, and before the users. Pay with
   `state._pay`, so that the ledger and the cash agree.
3. Write `profit_per_hour` with the same money. For a new kind of money, add its name to `Ledger.KINDS`, to
   `GameState.PROFIT_KINDS` if it is part of the daily profit, and to the names in the finances app.
4. Append the events to `state._events`, and name them in the header of the file. Write `mail` if an event also
   gives a mail. The texts are in `data/text/events.json` and `data/text/mail.json`.
5. Write `key`, `to_dict`, and `read`. An old save has no data for the area, so `read` accepts a value that is
   absent or wrong and keeps the value of a new game. The version of the file does not change.
6. Write the commands as functions of the area. A screen calls them with the state, and each one ends with
   `state._done`.
7. To change a value of the company, write `effect`. `GameState.EFFECTS` has the keys, such as `train_speed` and
   `power_price`, and each key is used at one place in the rules. The effects of all areas multiply.
8. To change what people think of the company, call `add_fame` and `add_trust` of `state.standing()` with a short
   reason. Both go from 0 to 100, and both go back slowly to the values of a new company.
9. Test the step, the save, and an old save with no data.

## 17. Order of work

| Version | Holds | Question that it answers |
|---|---|---|
| 0.1 | Garage, PC building, 230 parts, all speeds, chat models, subscription, power, heat, saves, finished graphics and sound | Is the main loop fun? |
| 0.2 | Four scenes, art overhaul, full garage, used parts, API, data choices, events, one rival | Does it stay fun for two hours? |
| 0.3 | Office, racks, employees, research, all rivals | Does growth change the game? |
| 0.4 | Server hall, blueprint view, contracts, investors | Is the late game still about building? |
| 1.0 | Data center, story, endings, challenges, achievements | Is it complete? |
| Later | Real tiny model, more model types, Steam Workshop, controller | |

The order inside version 0.1:

1. The simulation with 12 parts and tests, and no graphics.
2. The garage and the workbench, playable, in the final style.
3. The shop, training, models, business, and settings screens.
4. The catalog to 230 parts, in batches, with a source page for each part.
5. Sound, tutorial, title screen, and the polish list of section 14.

If the loop is not fun after step 2, change it before step 3.

### Not in the plan

Multiplayer, mobile, microtransactions, live generative AI, and first-person movement.

## 18. Decisions

Decided by the human: 2D, free, GPL-3.0, standalone, all GDScript, real product names,
speeds from paused to super fast, a much larger catalog, a polished look, and a parody
tone that mixes dry and absurd jokes.

The name Watts & Weights is the choice of the agent. The human can still change it.
