/// The season generator (AD-4): writes a season's complete dataset in the kit's file names and headers, the way the
/// product's loader reads them. Every kit row is kept byte for byte and the season's designed rows follow it, with
/// ids that start with the design's prefix. It also writes the <b>additions</b> folder: for each file that has
/// designed rows, the kit's header line and those rows only. It takes its design only as JSON text, exported from
/// the loader's accepted copy, and the kit files as the loader reads them. It reads no clock and no unseeded
/// randomness, so the same files, design and file list give byte-identical output.
/// <p>The design elements it writes are <b>forecasts</b>: one <b>demandPlan.csv</b> row each,
/// <b>&lt;idPrefix&gt;-DP-&lt;nnn&gt;</b> numbered from 1 in the design's order, with the start time 09:00:00 and the
/// unit Each. The design's <b>seed</b> changes nothing yet, because the forecasts are fully designed. The design's
/// <b>lateTrucks</b> are only checked: each must be the uid of a kit supply shipment still in transit, and the
/// generator writes no row for them, so the dataset is the same with or without them.</p>
Class OcuRush.Season.Generator Extends %RegisteredObject
{

/// Writes the dataset for <var>design</var> (the JSON text of the season's design) from the kit files in
/// <var>kitDir</var> into <var>outDir</var>: <b>dataset/</b> holds every kit file with the designed rows added,
/// <b>additions/</b> holds only the files that have designed rows. Which files, and in which order, is the
/// manifest's list of load names (<class>OcuRush.Install.KitManifest</class>). <var>summary</var> returns a dynamic
/// object with <b>files</b> (an array of objects with <b>file</b>, <b>kitRows</b>, <b>generatedRows</b> and the
/// <b>sha256</b> of the dataset file) and <b>dataset</b> (the SHA-256 over each file's name and hash, in the manifest's
/// order). Returns an error status, having written nothing, when the id prefix starts a kit uid or a designed row
/// names an id that the kit does not hold.
ClassMethod Generate(design As %String, kitDir As %String, outDir As %String, Output summary As %DynamicObject) As %Status
{
    Set summary = ""
    Set tFiles = []
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Do tFiles.%Push($Select(tEntry.%IsDefined("loadAs"): tEntry.loadAs, 1: tEntry.file))
    }
    Try {
        Set tResult = {}.%FromJSON(..Write(design, ##class(%File).NormalizeDirectory(kitDir), ##class(%File).NormalizeDirectory(outDir), tFiles.%ToJSON()))
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The generator stopped on a runtime error: " _ ex.DisplayString())
    }
    If tResult.%IsDefined("error") Return $$$ERROR($$$GeneralError, tResult.error)
    Set summary = tResult
    Return $$$OK
}

/// The generator's work, in Python: <var>design</var> is the design's JSON text, <var>kitDir</var> and
/// <var>outDir</var> are folder names with a trailing separator and <var>files</var> is the JSON array of the load
/// names. Returns the JSON text of the summary (<method>Generate</method>), or <b>{"error": "..."}</b> when it
/// refused, in which case nothing was written.
ClassMethod Write(design As %String, kitDir As %String, outDir As %String, files As %String) As %String [ Language = python ]
{
    import calendar, csv, hashlib, io, json, os, re

    kit_tables = {"products": "products.csv", "locations": "locations.csv"}
    plan_file = "demandPlan.csv"
    shipment_file = "supplyShipments.csv"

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
        in_transit = status_column >= 0 and any(
            row[0] == uid and len(row) > status_column and row[status_column] == "Shipped"
            for row in parsed[shipment_file][1:]
        )
        if not isinstance(uid, str) or not in_transit:
            return fail(where + " " + json.dumps(uid) + " is not a supply shipment in transit in the kit.")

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
