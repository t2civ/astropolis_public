# Modules

Modules are the physical infrastructure that implement operations.

Notes:

1. Modules have a one-to-many relationship with operations. Each module provides capacity for one or more operations, and each operation belongs to exactly one module.
2. Although described here in terms of individual units, modules are implemented as a continuous "capacity" value.
3. A module's capacity can be shifted ("reconfigured") among its enabled operations. E.g., Combustion Power Plants (which really represents a capacity of combustion plants) could be shifted from 70% Coal Power / 30% Methane Power to 40/60 over time. Speed and cost of reconfiguration are fixed properties of each module. This could represent anything from a major refitting/retooling/relocation to a minor operational adjustment, depending on the module.


## Energy

- **Solar Arrays** — Photovoltaic and concentrated solar thermal installations at all scales, from utility-scale solar farms to rooftop and building-integrated deployments. Primary power sources across the inner solar system. Concentrated solar thermal variants may provide facility or district heat.
- **Geothermal Plants** — Power stations extracting heat from planetary interiors via hydrothermal wells or engineered hot-rock systems. Applicable on Earth and tidally heated bodies. May provide facility or district heat.
- **Hydroelectric Dams** — River impoundment or run-of-river hydropower installations.
- **Wind Farms** — Utility-scale wind turbine arrays, onshore or offshore. Applicable on Earth, Mars, Venus upper atmosphere, and Titan.
- **Tidal Power Stations** — Tidal barrage or tidal stream turbine installations exploiting gravitational tidal forcing. Earth-only under foreseeable conditions.
- **Combustion Power Plants** — Utility-scale thermal power stations with boilers and gas turbines for burning hydrogen, methane, methanol, ethanol, liquid hydrocarbons, oil, or coal to generate electricity. May provide facility or district heat.
- **Fuel Cells** — Stationary fuel cell installations at all scales, from centralized grid-scale plants to small units for buildings, vehicles, and remote installations, operating on hydrogen, methane, or methanol. May provide facility or district heat.
- **LEU Nuclear Plants** — Light-water or heavy-water reactor power stations operating on low-enriched uranium fuel. May provide facility or district heat.
- **HEU Nuclear Reactors** — Compact high-enrichment uranium reactors for naval propulsion, space power, and other applications requiring high power density at small scale. May provide facility heat.
- **Thorium Nuclear Plants** — Thermal-breeder reactor power stations operating on thorium-cycle fuel with in-situ breeding of fissile uranium-233. May provide facility or district heat.
- **D-T Fusion Plants** — Deuterium–tritium fusion power stations with lithium tritium-breeding blankets. May provide facility or district heat.
- **D-³He Fusion Plants** — Deuterium–helium-3 fusion power stations producing substantially fewer neutrons than D-T designs. May provide facility or district heat.
- **³He-³He Fusion Plants** — Helium-3 fusion power stations producing no neutrons but requiring the highest ignition temperature of practical fusion cycles. May provide facility or district heat.
- **Radioisotope Generators** — Radioisotope thermoelectric or Stirling generator units using plutonium-238 or strontium-90. Low power density but extreme reliability and longevity; critical for deep outer solar system installations. Their heat sources are tens of tonnes of plutonium-238 a megawatt, an isotope made a few kilograms a year, so they power spacecraft and remote sites, never a grid. May provide facility heat.
- **Battery Banks** — Grid-scale battery storage: containerized lithium-ion cells with their inverters and transformers, charged while the sun shines and discharged in the dark; on a station, the batteries that carry it through eclipse. Units can instead be held in reserve, the electricity class's store, moving between the two over a month.
- **Radiators** — Panels of aluminium with coolant in their tubes, and the pumps, pipes and joints that bring a sealed place's heat to them. A unit sheds a megawatt from some eight hundred square meters facing both ways, at the warmth of a hot tap; a station's, which keep its air cool and run colder, are larger for what they shed.


## Extraction

- **Atmosphere Processors** — Cryogenic distillation, pressure-swing adsorption, membrane separation, or centrifugal processing plants for separating target gases from planetary atmospheres. On gas giants, represent atmospheric skimming or balloon-based harvesting systems.
- **Reservoirs & Treatment Plants** — Surface water collection, sedimentation, coagulation-flocculation, sand filtration, and disinfection facilities producing potable and industrial-grade fresh water from rivers, lakes, artificial reservoirs, and wells in the first 0.1 km of ground.
- **Brine Processing Plants** — Selective ion exchange, fractional crystallization, solvent extraction, and evaporation facilities for recovering dissolved minerals and salts from subsurface brines and inland saline water bodies.
- **Quarries** — Surface extraction operations for bulk stone and loose regolith, producing construction aggregate, dimension stone, and industrial or ISRU feedstock.
- **Mines (surface)** — Open-pit, strip, and placer mining capacity for solid resource extraction from surface strata to approximately 100 m depth. Target ore proportions adjustable over time.
- **Mines (near-surface)** — Underground and deep open-pit mining capacity for strata at approximately 0.1–0.5 km depth, including sub-seafloor operations on continental shelves.
- **Mines (subsurface)** — Underground mining capacity for strata at approximately 0.5–2.0 km depth.
- **Mines (deep subsurface)** — Underground mining capacity for deep strata at approximately 2.0–5.0 km depth.
- **Oil & Gas Wells (near-surface)** — Oil and gas wells drilled to formations at approximately 0.1–0.5 km depth, including offshore continental shelf, with their casing, wellheads, pumps and field equipment and the drilling and completing of them, nearly half their cost. They wear out as fast as a field's flow falls with no new wells drilled.
- **Water Wells (near-surface)** — Groundwater wells of approximately 0.1–0.5 km depth, with their casing, screens and pumps.
- **Oil & Gas Wells (subsurface)** — Oil and gas wells, as near the surface, to formations at approximately 0.5–2.0 km depth.
- **Water Wells (subsurface)** — Groundwater wells of approximately 0.5–2.0 km depth, with their casing, screens and pumps.
- **Oil & Gas Wells (deep subsurface)** — Oil and gas wells, as near the surface, to formations at approximately 2.0–5.0 km depth.
- **Oil & Gas Wells (extreme subsurface)** — Gas wells, as near the surface, to formations at approximately 5.0–12.0 km depth.
- **Desalination Plants** — Reverse osmosis, multi-stage flash distillation, or electrodialysis facilities producing fresh water from seawater, brackish water, or brine, the concentrated brine returned to its source. On ocean worlds, applicable to melt-probe or plume-sourced water.
- **Volatiles Extraction Plants** — Thermal processing, sublimation trapping, and mechanical extraction facilities for recovering water, carbon dioxide, ammonia, and other volatile species from ice deposits, permafrost, regolith, and brine reservoirs.
- **Volatiles Extraction Plants (alt)**, **Mines (subsurface alt)** — The same plants and mines working a second area beside the first at the same depth, such as a permanently shadowed polar crater beside the sunlit regolith, or the mare crust beside the highlands.
- **Hydrocarbon Processors** — Surface collection and primary separation infrastructure for liquid hydrocarbon bodies, principally Titan's methane–ethane seas.


## Refining

- **Oil Refineries** — Fractional distillation, catalytic cracking, and hydroprocessing facilities for crude oil. Produce liquid fuels, petrochemical naphtha, and industrial solvents with elemental sulfur recovery.
- **Iron-Nickel Refineries** — Pyrometallurgical and hydrometallurgical facilities for processing native iron–nickel alloy from asteroidal and other metallic sources, with recovery of cobalt, platinum-group metals, and other by-products.
- **Steel Mills** — Integrated iron and steel production facilities encompassing blast furnaces, direct-reduction units, basic oxygen furnaces, and electric arc furnaces. Capacity adjustable among ore-reduction and steelmaking methods over time.
- **Solar Furnaces** — Concentrated-sunlight thermal processing facilities for direct solar reduction and melting of metals. Sited at high-insolation locations such as lunar or Mercurian polar crater rims, or on solar-tracking platforms on slowly rotating bodies.
- **Aluminium Smelters** — Electrolytic smelting facilities for aluminium production, covering Hall–Héroult, carbothermal reduction, and molten-salt electrolysis processes. Off-Earth variants processing anorthositic feedstock co-produce oxygen.
- **Industrial Metals Smelters** — Smelting, solvent extraction, and electrorefining facilities for base metals including copper, nickel, zinc, chromium, manganese, titanium, and others. Sulfide smelting generates sulfuric acid as a co-product.
- **Precious Metals Refineries** — Fire assay, chlorination, solvent extraction, and electrorefining facilities for gold, silver, and platinum-group metals from ores, concentrates, and intermediate feeds such as anode slimes.
- **Rare Earths Refineries** — Acid or alkali digestion and multi-stage solvent extraction facilities for separating rare-earth concentrates into individual oxide and metal products.
- **Uranium Processing Plants** — Leaching, solvent extraction, and fluorination facilities for converting uranium ore through yellowcake to purified uranium hexafluoride at natural isotopic assay.
- **Regolith Processing Plants** — Bulk electrochemical or carbothermic reduction facilities for extracting oxygen and metal–metalloid separates from unsorted regolith without prior ore beneficiation. Key early-stage ISRU installations on airless bodies and Mars.
- **Isotope Separation Plants** — Cryogenic distillation and electrolysis cascade facilities for separating deuterium from natural-abundance hydrogen or water to produce fusion-grade fuel.
- **Recycling Centers** — Municipal waste collection, mechanical and optical sorting, and material recovery facilities with waste-to-energy incineration or plasma gasification for non-recyclable residual. Essential for mass-closure in space habitats.
- **Industrial Recycling Facilities** — Crushing, screening, and sorting plants that turn ash, slag, rubble, and works' residues into aggregate.
- **Nuclear Fuel Reprocessing Plants** — Aqueous or pyrochemical separation facilities for recovering fissile material from irradiated uranium and thorium fuel assemblies and concentrating fission products into vitrified high-level waste.


## Conversions/Synthesis

- **Electrolysis Plants** — Electrochemical facilities for splitting water into hydrogen and oxygen or reducing carbon dioxide to carbon monoxide and oxygen. PEM, alkaline, and solid-oxide cell types. Fundamental ISRU installations throughout the solar system.
- **Catalytic Reactor Plants** — Catalytic reactor facilities for gas-phase chemical conversions including Sabatier methanation, methane reforming, water-gas shift, methanol synthesis from carbon monoxide or carbon dioxide, Fischer–Tropsch hydrocarbon synthesis, and high-pressure Haber–Bosch catalytic synthesis of ammonia from hydrogen and nitrogen.
- **Gasification Plants** — Thermal gasification facilities converting coal, biomass, and other solid carbonaceous feedstocks to synthesis gas under controlled oxygen and steam injection.
- **Pyrolysis Plants** — Thermal decomposition facilities operating under oxygen-excluded or oxygen-limited conditions. Produce coke, biochar, solid carbon, and co-product gases and liquids from coal, biomass, or methane.
- **Air Capture Plants** — Banks of fans that draw air through beds of sorbent, which hold its carbon dioxide and give it up when warmed, beside mills that grind rock for the gas to turn to stone in. They keep carbon out of the air for good, wherever power is cheap and somebody pays for it. None of any size ran in 2015.
- **Polymer Plants** — Polymerization reactor facilities producing thermoplastics, thermosets, elastomers, and synthetic fibers from petrochemical, Fischer–Tropsch, or methanol-to-olefins feedstocks.
- **Chemical Plants** — Large-scale process facilities for commodity chemical production including chlor-alkali electrolysis, sulfuric acid contact process, nitric acid oxidation, phosphoric acid digestion, and downstream inorganic intermediates.
- **Fine Chemicals Plants** — Formulation and synthesis plants for paints and coatings, adhesives and sealants, pesticides, surfactants, dyes and pigments, catalysts and electronic-grade reagents.
- **Concrete Plants** — Calcination kilns, clinker grinding mills, and batching facilities for cement and concrete production. Off-Earth variants include sintered-regolith binder and sulfur-concrete processing.
- **Glass/Ceramics Plants** — Melting furnaces and forming facilities for flat glass, fiber glass, technical ceramics, and refractory products. Off-Earth, basaltic regolith serves as a near-complete feedstock.
- **Semiconductor Materials Fabs** — Ultra-clean crystal growth, wafer fabrication, and epitaxial deposition facilities for silicon, gallium arsenide, silicon carbide, and compound semiconductor materials.
- **Propellant Plants** — Energetic materials mixing, casting, and curing facilities for solid rocket propellant production with grain geometry design for thrust profiling.
- **Fertilizer Plants** — Compounding and granulation facilities blending ammonia, phosphate, potash, sulfur-derived acids, and micronutrients into NPK and specialty fertilizer products.


## Manufacturing

- **Construction Yards** — On-site assembly, civil engineering, and installation capacity for fixed infrastructure including buildings, roads, tunnels, landing pads, launch facilities, power distribution networks, pipelines, pressurized habitats, and radiation shielding, and the crews and site engineers who inspect, overhaul, and dismantle plant.
- **Space Yards** — Dedicated yard facilities for fabrication and final assembly of heavy-lift launch vehicles and large interplanetary transports, analogous to naval shipyards. Encompasses heavy tooling, large-bay construction halls, and orbital or surface assembly infrastructure.
- **Transport Factories** — Large-scale fabrication and final assembly facilities for ground vehicles, aircraft, marine vessels, small-to-medium spacecraft, EVA mobility units, and spacesuits, integrating structural, propulsion, avionics, and life-support subsystems.
- **Metal Fabrication Works** — Cutting, welding, forming, machining, galvanizing, and assembly facilities for steel and aluminium structural products including beams, plate, pipe, pressure vessels, extrusions, and prefabricated modules.
- **Composites Facilities** — Fiber-reinforced polymer and metal-matrix composite fabrication and assembly facilities for layup, filament winding, pultrusion, curing, and integration of composite materials into panels, overwrapped pressure vessels, fairings, and inflatable habitat shells.
- **Textiles Mills** — Spinning, weaving, knitting, nonwoven, and coating facilities for textiles made for their function, from nonwovens, glass-fiber fabrics, tire cord, and woven sacks to high-performance fabrics including aramid, UHMWPE, carbon-fiber cloth, PTFE membranes, multilayer insulation blankets, and spacesuit soft goods.
- **Heavy Manufacturing Plants** — Casting, forging, machining, winding, and assembly facilities for turbines, engines, pumps, compressors, heat exchangers, machine tools, generators, transformers, electric motors, and other heavy mechanical and electrical equipment.
- **Precision Manufacturing Plants** — Controlled-environment fabrication and assembly facilities for scientific instruments, medical devices and supplies, lithography systems, optical systems, and navigation hardware requiring tight tolerances and specialty materials.
- **Electronics Factories** — Printed-circuit-board fabrication, semiconductor packaging, surface-mount assembly, display production, and system integration facilities for general-purpose computing, communications, and sensor hardware.
- **Advanced Processor Fabs** — Extreme-ultraviolet lithography, high-bandwidth memory stacking, and advanced-packaging facilities for fabrication of high-performance tensor processors and neuromorphic computing hardware.
- **Robotics Factories** — Fabrication and integration facilities for robotic manipulators, autonomous mobile platforms, and AI-hardware systems, combining structural, actuator, sensor, and advanced processor subsystems.
- **Solar Panel Factories** — Photovoltaic module production lines covering silicon ingot slicing, cell fabrication or thin-film deposition, glass encapsulation, aluminium framing, and copper interconnect wiring.
- **Battery Factories** — Electrode coating, cell stacking, electrolyte filling, formation cycling, and battery-pack assembly facilities for lithium-ion and successor solid-state chemistries.
- **Nuclear Fuel Fabrication Plants** — Uranium enrichment cascades, fuel pellet sintering, cladding tube loading, and fuel bundle assembly for low-enriched, high-enriched, and thorium-cycle reactor fuels. Produce depleted uranium hexafluoride tails as a by-product of enrichment.
- **Consumer Goods Factories** — Mass-production facilities for furniture, clothing, housewares, paper products, personal care and cleaning products, recreational goods, and the luxury goods of specialty goods.


## Biological

- **Crew Systems** — Integrated environmental control and life support hardware for crewed spacecraft, stations, and surface habitats, including atmosphere processors, water recovery units, thermal control systems, fire suppression, and radiation protection.
- **Cities & Towns** — Built environment of human settlements encompassing residential, commercial, transportation, utility, and public-service infrastructure from small outposts to major metropolitan areas.
- **Machine Halls** — Plain sheds where robots stand between shifts: a steel frame and roof on a concrete slab, with rows of docks and their power. Neither pressurized, heated nor aired. A unit holds a thousand, two square meters each, half of it aisle.
- **Industrial Farms** — Large-scale mechanized farms that grow crops on open land under ambient atmospheric conditions.
- **Smallholdings** — Small family farm plots with their hand tools, sheds, wells and terraces.
- **Controlled-Environment Farms** — Sealed pressurized greenhouses or habitat grow modules for crop cultivation with artificial or filtered lighting, active atmosphere management, water recycling, and nutrient delivery.
- **Livestock Barns** — Confinement houses, feedlots, milking parlours and feed stores where pigs, poultry and dairy and beef cattle are raised on grain, oilmeal, silage and straw.
- **Smallholder Pens** — The stalls, sheds and yards where smallholders keep a few cattle, buffalo, goats, pigs or poultry.
- **Ranches** — Fenced pasture with its water points, corrals and machinery, where cattle and sheep graze.
- **Pastoral Herds** — Herders' camps, folds and wells on open rangeland, where cattle, sheep, goats and camels graze under watch.
- **Artisanal Kitchens** — Small bakeries, breweries, creameries and kitchens where craft food is made by hand.
- **Artisanal Workshops** — Small-scale handcraft workshops for pottery, handmade textiles, woodcraft, leatherwork, and other artisanal non-food goods.
- **Commercial Fishing Fleets** — Marine and freshwater wild-capture fishing vessels with shore-side landing and processing infrastructure.
- **Small Fishing Boats** — Small wooden and fiberglass boats with outboard motors and simple gear.
- **Aquaculture Farms** — Open-water marine or freshwater farming installations for fish, shellfish, and seaweed using net pens, longlines, or pond systems.
- **Small Fish Ponds** — Earthen household and village fish ponds with simple nets and pens.
- **Controlled-Environment Aquaculture Facilities** — Sealed recirculating aquaculture systems for fish, shellfish, and algae production in isolated or off-Earth installations where open-water farming is unavailable.
- **Forestry Operations** — Managed tree plantations and harvest operations producing timber, pulp, and biomass feedstock under open atmospheric conditions.
- **Smallholder Woodlots** — Village and farm woodlots with hand tools and carts.
- **Algal Cultivation Facilities** — Photobioreactor and open-pond installations for microalgae and cyanobacteria cultivation. Produce food-grade biomass and industrial biofeedstock; co-produce oxygen via photosynthesis.
- **Bioreactor Facilities** — Industrial bioreactor installations for cellular agriculture, ethanol fermentation, and general-purpose fermentation of enzymes, amino acids, organic acids, and biopolymers.
- **Food Preserving Plants** — Mills, refineries, oil presses, canneries, bottlers, breweries and other plants that make farm products into food that keeps without cold, and pack it. They make the shelf-stable meals and rations a space economy ships before its farms.
- **Fresh Food Plants** — Meat packing and processing plants, dairies, industrial bakeries and freezing plants that make food that needs cold or is eaten within days.
- **Biogas Digesters** — Anaerobic digestion installations converting organic waste, crop residues, and sewage sludge to methane-rich biogas and nutrient-dense digestate.
- **Biomass Conversion Plants** — Hydrothermal liquefaction, catalytic pyrolysis-upgrading, and transesterification facilities converting biomass and biological lipids to liquid hydrocarbon fuels.
- **Pharmaceutical Plants** — Chemical synthesis, fermentation, purification, and formulation facilities for drugs, vaccines, biologics, and medical compounds.
- **Soil Conditioning Facilities** — Composting, amendment blending, pH adjustment, nutrient loading, and regolith remediation operations for preparing agricultural growth media. Critical ISRU step for establishing agriculture on extraterrestrial surfaces.
- **Wastewater Treatment Plants** — Biological, chemical, and membrane processing facilities for sewage, greywater, and mixed organic waste, with water reclamation and nutrient recovery. Critical water- and mass-closure infrastructure for off-Earth habitats.


## Services

- **Scalar Compute Nodes** — Installations of general-purpose (CPU-class) processors, memory, storage, and networking with their power and cooling, from server rooms and data centers to, in time, orbiting compute platforms. The substrate for everyday business, control, and transaction computing. Off-Earth, sited where power is plentiful and waste heat is readily rejected.
- **Tensor Compute Nodes** — Installations of accelerated (GPU/tensor-class) hardware optimized for machine-learning and large-scale numerical workloads, with the dense power delivery and cooling such accelerators demand. Power- and heat-intensive; favor sites with abundant energy and strong heat rejection.
- **Neuromorphic Nodes** — Installations of brain-inspired, event-driven processors for highly efficient cognitive computing. Compact and frugal in power relative to their throughput; a frontier facility type that matures as the hardware does.
- **Professional & Business Offices** — Office establishments housing professional and business firms — advisory, legal, accounting, marketing, administrative, security, design, and facilities-management practices. Generic commercial floorspace adaptable to many white-collar uses.
- **Communications & Media Networks** — Transmission and broadcast infrastructure: network nodes, relays, antennas, ground stations, and exchanges, together with the studios and distribution systems that produce and deliver content. The connective tissue linking settlements, vehicles, and worlds.
- **Financial Centers** — Banking, investment, and insurance establishments: institutions that take deposits, extend credit, allocate capital, and underwrite risk.
- **Research Laboratories** — Scientific and engineering research establishments: laboratories, test beds, prototyping shops, and experimental facilities across the physical, biological, and computational sciences.
- **Observatories** — Telescopes on the ground and in orbit, for light, radio and what lies beyond them, and the satellites that watch the world below, each with its control rooms and the archive its images go to. A unit is one such instrument.
- **Exchanges** — Organized marketplaces and clearing houses where commodities and contracts are traded, settlement is guaranteed, and deliveries are coordinated for dispatch.
- **Transport & Logistics Hubs** — Passenger infrastructure: transit stations, airports, passenger terminals, and spaceport surface operations that move people within a body.
- **Dry-Cask Stores** — Independent installations for spent nuclear fuel and radioactive waste: welded steel canisters in concrete overpacks on shielded pads, passively cooled, with the transfer casks and cranes that load them and the staff who watch them. A unit holds a tonne; its space is what it sells.
- **Warehouses & Silos** — General stores for solid goods: steel sheds and bins on concrete slabs, silos and open stockyards, with the conveyors, stackers and forklifts that fill and empty them. A unit holds a tonne of the bulk class; its space is what it sells.
- **Volatile Tanks** — Sealed tanks for water and volatile gases at ambient temperature: covered tanks and reservoirs for water, and pressure vessels for carbon dioxide and sulfur dioxide. A unit holds a tonne of the ice and volatile class; its space is what it sells.
- **Tank Farms** — Fields of welded steel tanks for liquids at ambient temperature, in bunded yards with their pumps, piping and fire systems. A unit holds a tonne of the liquid class; its space is what it sells.
- **Cryogenic Tanks** — Insulated tanks for liquefied gases: double-walled vessels of nickel steel in concrete, with the compressors that reliquefy what boils off. A unit holds a tonne of the cryogenic class; its space is what it sells.
- **Vaults** — Secure, climate-controlled stores for what is dear, fragile or hazardous: bonded warehouses, cleanrooms and vaults, guarded and watched. A unit holds a tonne of the special-handling class; its space is what it sells.
- **Cold Stores** — Refrigerated warehouses for what spoils: insulated halls held chilled or frozen by their refrigeration plant. A unit holds a tonne of the perishables class; its space is what it sells.
- **Retail & Commercial Centers** — Consumer-facing establishments: shops and markets, hotels and restaurants, entertainment venues, and personal-service businesses. The commercial fabric of a settlement.
- **Hospitals & Clinics** — Medical establishments: hospitals, clinics, surgeries, diagnostic centers, and pharmacies, equipped for diagnosis, treatment, and care.
- **Schools & Universities** — Educational establishments: schools, colleges, universities, and vocational and training institutions.
- **Civic & Government Buildings** — Public administration and service buildings: government offices, courts, security and emergency services, and other civic institutions.
- **Utility & Sanitation Networks** — Distribution and collection infrastructure: water mains and pumping, power and gas distribution grids, sewerage, and waste-collection and recycling systems serving premises and settlements.
- **Heating Systems** — The boilers, furnaces, stoves, heaters and water tanks of homes, offices, shops and schools, with their radiators and pipes, that warm rooms, heat water and cook. They burn gas, coal, or wood and straw, or run on power. A unit gives a megawatt of heat on average over the year, some 500 homes' in a cool land, winter's peak in its size.
- **Heating Networks** — Insulated pipes under the streets, their pumps, and a substation in each building, that bring homes the heat power stations throw off. A unit brings a megawatt on average over the year where homes stand closest, some 500 flats' in a cool land, and less where they stand apart.
- **Cooling Systems** — The air conditioners, chillers and fans of homes, offices, shops and schools, and homes' refrigerators and freezers. A unit takes out a megawatt on average over the year, so its bill of materials holds the plant that a summer's peak takes.
- **Power Grids** — Transmission lines, towers, substations and transformers, and the distribution networks that carry electricity to its users.
- **Pipelines** — Water mains, oil and product lines and gas transmission, with their pumping and compressor stations. Its stations can burn gas or run on electricity; changing over is replacing their drives.
- **Freight Networks** — Roads, railways and waterways with the vehicles that run on them, or a Moon base's haul roads and rovers. Its fleet can run on fuel, on electrified lines or on batteries; changing over is replacing much of the fleet, and electrifying a line.
