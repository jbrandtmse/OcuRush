/// The season generator (AD-4): writes a season's complete dataset in the kit's file names and headers, the way the
/// product's loader reads them. Every kit row is kept byte for byte and the season's designed rows follow it, with
/// ids that start with the design's prefix. It also writes the <b>additions</b> folder: for each file that has
/// designed rows, the kit's header line and those rows only. It takes its design only as JSON text, exported from
/// the loader's accepted copy, the season's day 0 and the kit files as the loader reads them. It reads no clock and no unseeded
/// randomness, so the same files, design, day 0 and file list give byte-identical output.
/// <p>What each design element writes, every id numbered from 1 in the design's order with three digits:</p>
/// <ul>
/// <li><b>forecasts</b>: one <b>demandPlan.csv</b> row each, <b>&lt;idPrefix&gt;-DP-&lt;nnn&gt;</b>, with the start time 09:00:00 and the unit Each.</li>
/// <li><b>trucks</b>: for each, a shipment in <b>supplyShipments.csv</b>, <b>&lt;idPrefix&gt;-SS-&lt;nnn&gt;</b>, status Shipped, shipped on day 0 and due on
/// the truck's <b>eta</b> at 09:00:00, with no delivery date, transport mode or coordinate; its line in <b>supplyShipmentLines.csv</b>,
/// <b>&lt;idPrefix&gt;-SS-&lt;nnn&gt;-10</b>, for the truck's part and quantity; the purchase order it fills in <b>purchaseOrders.csv</b>, <b>&lt;idPrefix&gt;-PO-&lt;nnn&gt;</b>
/// (status FullShip, like the kit's orders of trucks in transit), and its line in <b>purchaseOrderLines.csv</b>, <b>&lt;idPrefix&gt;-PO-&lt;nnn&gt;-10</b>. The order and its
/// line are worth the quantity at the kit's unit cost of the part, in dollars to the cent: the sum of <b>Value</b> over the sum of
/// <b>Quantity</b> of the part's kit order lines.</li>
/// <li><b>lots</b>: one <b>productInventory.csv</b> row each, <b>&lt;idPrefix&gt;-LOT-&lt;nnn&gt;</b>, with the expiry time 09:00:00 and the unit Each.</li>
/// <li><b>lateTrucks</b> are only checked: each must be the uid of a kit supply shipment still in transit or of a designed truck, and the
/// generator writes no row for them, so the dataset is the same with or without them.</li>
/// </ul>
/// <p>The design's <b>seed</b> is kept for the design and changes no row yet, because every row is designed. The design's day-0 exceptions
/// and slip range are read by the tests and the play-through, not by the generator.</p>
Class OcuRush.Season.Generator Extends %RegisteredObject
{

/// Writes the dataset for <var>design</var> (the JSON text of the season's design) from the kit files in
/// <var>kitDir</var> into <var>outDir</var>, for the season whose day 0 is the ISO date <var>dayZero</var> (the shipping date of the designed trucks and the date their orders
/// are placed; it may be "" for a design that adds no truck): <b>dataset/</b> holds every kit file with the designed rows added,
/// <b>additions/</b> holds only the files that have designed rows. Which files, and in which order, is the
/// manifest's list of load names (<class>OcuRush.Install.KitManifest</class>). <var>summary</var> returns a dynamic
/// object with <b>files</b> (an array of objects with <b>file</b>, <b>kitRows</b>, <b>generatedRows</b> and the
/// <b>sha256</b> of the dataset file) and <b>dataset</b> (the SHA-256 over each file's name and hash, in the manifest's
/// order). Returns an error status, having written nothing, when the id prefix starts a kit uid or a designed row
/// names an id that the kit does not hold.
ClassMethod Generate(design As %String, kitDir As %String, outDir As %String, Output summary As %DynamicObject, dayZero As %String = "") As %Status
{
    Set summary = ""
    Set tFiles = []
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Do tFiles.%Push($Select(tEntry.%IsDefined("loadAs"): tEntry.loadAs, 1: tEntry.file))
    }
    Try {
        Set tResult = {}.%FromJSON(..Write(design, ##class(%File).NormalizeDirectory(kitDir), ##class(%File).NormalizeDirectory(outDir), tFiles.%ToJSON(), dayZero))
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The generator stopped on a runtime error: " _ ex.DisplayString())
    }
    If tResult.%IsDefined("error") Return $$$ERROR($$$GeneralError, tResult.error)
    Set summary = tResult
    Return $$$OK
}

/// The generator's work, in Python: <var>design</var> is the design's JSON text, <var>kitDir</var> and
/// <var>outDir</var> are folder names with a trailing separator, <var>files</var> is the JSON array of the load
/// names and <var>dayZero</var> is the season's day 0 (ISO date) or "". Returns the JSON text of the summary (<method>Generate</method>), or <b>{"error": "..."}</b> when it
/// refused, in which case nothing was written.
ClassMethod Write(design As %String, kitDir As %String, outDir As %String, files As %String, dayZero As %String = "") As %String [ Language = python ]
{
    import calendar, csv, decimal, hashlib, io, json, os, re

    kit_tables = {"products": "products.csv", "locations": "locations.csv", "suppliers": "suppliers.csv", "carriers": "carriers.csv"}
    plan_file = "demandPlan.csv"
    shipment_file = "supplyShipments.csv"
    shipment_line_file = "supplyShipmentLines.csv"
    order_file = "purchaseOrders.csv"
    order_line_file = "purchaseOrderLines.csv"
    stock_file = "productInventory.csv"

    def fail(message):
        return json.dumps({"error": message})

    try:
        design = json.loads(design)
        names = json.loads(files)
    except ValueError as e:
        return fail("The design or the file list is not JSON: " + str(e))
    if not isinstance(design, dict):
        return fail("The design must be a JSON object.")
    prefix = design.get("idPrefix")
    if not isinstance(prefix, str) or not re.fullmatch("[A-Z]{2,4}", prefix):
        return fail("design.idPrefix must be two to four uppercase letters.")
    forecasts = design.get("forecasts", [])
    if not isinstance(forecasts, list):
        return fail("design.forecasts must be an array.")
    trucks = design.get("trucks", [])
    if not isinstance(trucks, list):
        return fail("design.trucks must be an array.")
    lots = design.get("lots", [])
    if not isinstance(lots, list):
        return fail("design.lots must be an array.")
    for needed, rows, member in (
        ((shipment_file, shipment_line_file, order_file, order_line_file), trucks, "trucks"),
        ((stock_file,), lots, "lots"),
    ):
        for name in needed:
            if rows and name not in names:
                return fail("The file list does not name " + name + ", which the designed " + member + " need.")
    if plan_file not in names:
        return fail("The file list does not name " + plan_file + ", which the designed forecasts need.")

    raw = {}
    parsed = {}
    for name in names:
        path = os.path.join(kitDir, name)
        if not os.path.isfile(path):
            return fail("The kit file " + name + " is missing from " + kitDir + ".")
        with open(path, "rb") as f:
            raw[name] = f.read()
        text = raw[name].decode("utf-8", errors="replace")
        rows = [r for r in csv.reader(io.StringIO(text, newline="")) if r]
        if not rows:
            return fail("The kit file " + name + " is empty.")
        parsed[name] = rows

    ids = {}
    for name in names:
        for row in parsed[name][1:]:
            if row[0].startswith(prefix + "-"):
                return fail("design.idPrefix " + prefix + " is the start of the kit uid " + row[0] + " in " + name + "; a season prefix must start no kit uid.")
        ids[name] = set(row[0] for row in parsed[name][1:])

    generated = {name: [] for name in names}
    for name, width, rows in (
        (shipment_file, 13, trucks), (shipment_line_file, 9, trucks), (order_file, 9, trucks), (order_line_file, 9, trucks), (stock_file, 6, lots),
    ):
        if rows and len(parsed[name][0]) != width:
            return fail("The kit file " + name + " has " + str(len(parsed[name][0])) + " columns, and the generator writes " + str(width) + ".")
    for n, forecast in enumerate(forecasts):
        where = "design.forecasts[" + str(n) + "]"
        if not isinstance(forecast, dict):
            return fail(where + " must be an object.")
        for field, table in (("product", "products"), ("location", "locations")):
            value = forecast.get(field)
            if kit_tables[table] not in ids or value not in ids[kit_tables[table]]:
                return fail(where + "." + field + " " + json.dumps(value) + " is not a uid in the kit's " + kit_tables[table] + ".")
        start = forecast.get("start")
        match = re.fullmatch(r"([0-9]{4})-([0-9]{2})-([0-9]{2})", start) if isinstance(start, str) else None
        if not match or not 1 <= int(match.group(2)) <= 12 or not 1 <= int(match.group(3)) <= calendar.monthrange(int(match.group(1)), int(match.group(2)))[1]:
            return fail(where + ".start " + json.dumps(start) + " is not a real date written YYYY-MM-DD.")
        for field in ("days", "quantity"):
            value = forecast.get(field)
            if isinstance(value, bool) or not isinstance(value, int) or value < 1:
                return fail(where + "." + field + " must be a whole number of at least 1.")
        generated[plan_file].append([
            prefix + "-DP-" + format(n + 1, "03d"),
            forecast["product"],
            forecast["location"],
            start + " 09:00:00",
            str(forecast["days"]),
            str(forecast["quantity"]),
            "Each",
        ])

    def real_date(value):
        match = re.fullmatch(r"([0-9]{4})-([0-9]{2})-([0-9]{2})", value) if isinstance(value, str) else None
        return bool(match) and 1 <= int(match.group(2)) <= 12 and 1 <= int(match.group(3)) <= calendar.monthrange(int(match.group(1)), int(match.group(2)))[1]

    def whole(value):
        return not isinstance(value, bool) and isinstance(value, int) and value >= 1

    def check_ids(where, row, fields):
        for field, table in fields:
            value = row.get(field)
            if kit_tables[table] not in ids or not isinstance(value, str) or value not in ids[kit_tables[table]]:
                return fail(where + "." + field + " " + json.dumps(value) + " is not a uid in the kit's " + kit_tables[table] + ".")
        return None

    unit_cost = {}
    if trucks:
        if not real_date(dayZero):
            return fail("The designed trucks need the season's day 0, a real date written YYYY-MM-DD; it was " + json.dumps(dayZero) + ".")
        header = parsed[order_line_file][0]
        part_column, quantity_column, value_column = header.index("ProductId"), header.index("Quantity"), header.index("Value")
        sums = {}
        for line in parsed[order_line_file][1:]:
            quantity, value = decimal.Decimal(line[quantity_column]), decimal.Decimal(line[value_column])
            held = sums.get(line[part_column], (decimal.Decimal(0), decimal.Decimal(0)))
            sums[line[part_column]] = (held[0] + quantity, held[1] + value)
        unit_cost = sums
    for n, truck in enumerate(trucks):
        where = "design.trucks[" + str(n) + "]"
        if not isinstance(truck, dict):
            return fail(where + " must be an object.")
        problem = check_ids(where, truck, (("supplier", "suppliers"), ("carrier", "carriers"), ("part", "products"), ("location", "locations")))
        if problem:
            return problem
        if not real_date(truck.get("eta")):
            return fail(where + ".eta " + json.dumps(truck.get("eta")) + " is not a real date written YYYY-MM-DD.")
        if not whole(truck.get("quantity")):
            return fail(where + ".quantity must be a whole number of at least 1.")
        quantity, value = unit_cost.get(truck["part"], (decimal.Decimal(0), decimal.Decimal(0)))
        if quantity <= 0:
            return fail(where + ".part " + json.dumps(truck["part"]) + " has no order line in the kit's " + order_line_file + " to take a unit cost from.")
        cost = (value * truck["quantity"] / quantity).quantize(decimal.Decimal("0.01"), rounding=decimal.ROUND_HALF_UP)
        text = format(cost, "f")
        if text.endswith("0"):
            text = text[:-1]
        number = format(n + 1, "03d")
        shipment, order = prefix + "-SS-" + number, prefix + "-PO-" + number
        eta = truck["eta"] + " 09:00:00"
        generated[shipment_file].append([shipment, truck["supplier"], "Shipped", truck["carrier"], truck["supplier"], truck["location"], dayZero + " 09:00:00", eta, "", eta, eta, "", ""])
        generated[shipment_line_file].append([shipment + "-10", shipment, "10", order + "-10", order, "10", truck["part"], str(truck["quantity"]), "Each"])
        generated[order_file].append([order, truck["supplier"], "FullShip", dayZero, truck["location"], text, "USD", dayZero, truck["eta"]])
        generated[order_line_file].append([order + "-10", order, "10", truck["part"], str(truck["quantity"]), "Each", "Active", text, "USD"])
    for n, lot in enumerate(lots):
        where = "design.lots[" + str(n) + "]"
        if not isinstance(lot, dict):
            return fail(where + " must be an object.")
        problem = check_ids(where, lot, (("part", "products"), ("location", "locations")))
        if problem:
            return problem
        if not whole(lot.get("quantity")):
            return fail(where + ".quantity must be a whole number of at least 1.")
        if not real_date(lot.get("expires")):
            return fail(where + ".expires " + json.dumps(lot.get("expires")) + " is not a real date written YYYY-MM-DD.")
        generated[stock_file].append([prefix + "-LOT-" + format(n + 1, "03d"), lot["location"], lot["part"], str(lot["quantity"]), "Each", lot["expires"] + " 09:00:00"])

    designed_trucks = set(prefix + "-SS-" + format(n + 1, "03d") for n in range(len(trucks)))
    late_trucks = design.get("lateTrucks", [])
    if not isinstance(late_trucks, list):
        return fail("design.lateTrucks must be an array.")
    if late_trucks and shipment_file not in names:
        return fail("The file list does not name " + shipment_file + ", which the late trucks need.")
    if late_trucks:
        header = parsed[shipment_file][0]
        status_column = header.index("Status") if "Status" in header else -1
    for n, truck in enumerate(late_trucks):
        where = "design.lateTrucks[" + str(n) + "].shipment"
        uid = truck.get("shipment") if isinstance(truck, dict) else None
        in_transit = uid in designed_trucks or (status_column >= 0 and any(
            row[0] == uid and len(row) > status_column and row[status_column] == "Shipped"
            for row in parsed[shipment_file][1:]
        ))
        if not isinstance(uid, str) or not in_transit:
            return fail(where + " " + json.dumps(uid) + " is not a supply shipment in transit in the kit or a designed truck.")

    def encode(rows):
        out = io.StringIO(newline="")
        csv.writer(out, lineterminator="\r\n").writerows(rows)
        return out.getvalue().encode("utf-8")

    dataset_dir = os.path.join(outDir, "dataset")
    additions_dir = os.path.join(outDir, "additions")
    os.makedirs(dataset_dir, exist_ok=True)
    os.makedirs(additions_dir, exist_ok=True)
    summary = []
    overall = hashlib.sha256()
    for name in names:
        body = raw[name]
        if body and not body.endswith(b"\n"):
            body += b"\r\n"
        added = encode(generated[name])
        content = body + added
        with open(os.path.join(dataset_dir, name), "wb") as f:
            f.write(content)
        addition = os.path.join(additions_dir, name)
        if generated[name]:
            header = body.split(b"\n", 1)[0].rstrip(b"\r") + b"\r\n"
            with open(addition, "wb") as f:
                f.write(header + added)
        elif os.path.exists(addition):
            os.remove(addition)
        digest = hashlib.sha256(content).hexdigest()
        overall.update((name + "\n" + digest + "\n").encode("utf-8"))
        summary.append({"file": name, "kitRows": len(parsed[name]) - 1, "generatedRows": len(generated[name]), "sha256": digest})
    return json.dumps({"files": summary, "dataset": overall.hexdigest()})
}

}
