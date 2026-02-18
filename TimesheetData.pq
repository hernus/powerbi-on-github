let
    Today = Date.From(DateTime.LocalNow() + #duration(2,12,0,0)),
    StartOfWeek = Date.StartOfWeek(Today, Day.Monday),
    StartOfMonth = Date.StartOfMonth(Today),
    CutoffDate = if StartOfWeek > StartOfMonth then StartOfWeek else StartOfMonth,
    Source = time_entries,
    Category = Table.AddColumn(Source, "Category", each if [client.id] = "14246450" then "LEAVE" else if [billable] = true then "BILLABLE" else "NON-BILLABLE"),
    #"merge HRC Client" = Table.NestedJoin(Category, {"client.id"}, hrc_client, {"harvestid"}, "hrc_client", JoinKind.LeftOuter),
    #"Expanded hrc_client" = Table.ExpandTableColumn(#"merge HRC Client", "hrc_client", {"Project Practice"}, {"hrc_client.Project Practice"}),
    #"Changed Type6" = Table.TransformColumnTypes(#"Expanded hrc_client", {{"project.id", type text}}),
    #"merge hrc_project" = Table.NestedJoin(#"Changed Type6", {"project.id"}, hrc_project, {"Harvest ID"}, "hrc_project", JoinKind.LeftOuter),
    #"Expanded hrc_project" = Table.ExpandTableColumn(#"merge hrc_project", "hrc_project", {"hrc_practicename"}, {"hrc_project.hrc_practicename"}),
    #"Project Practice" = Table.AddColumn(#"Expanded hrc_project", "Project's Practice", each [hrc_project.hrc_practicename]),
    #"Removed Columns1" = Table.RemoveColumns(#"Project Practice", {"hrc_project.hrc_practicename"}),
    #"Changed Type7" = Table.TransformColumnTypes(#"Removed Columns1", {{"Project's Practice", type text}}),
    #"Column Days" = Table.AddColumn(#"Changed Type7", "Days", each [hours] / 8, type number),
    #"Add Column: Week" = Table.AddColumn(#"Column Days", "Week", each (Date.ToText(Date.StartOfWeek([date]),"YYYY-MM-DD")), type text),
    #"Week of" = Table.AddColumn(#"Add Column: Week", "Week of", each Date.StartOfWeek([date]), type date),
    #"Add Month" = Table.AddColumn(#"Week of", "Month", each Text.Combine({
    Date.ToText([date], "yyyy"),
    "-",
    Date.ToText([date],"MM")
    }), type text),
    #"Add MOnth offset" = Table.AddColumn(#"Add Month", "Month Offset", each (Date.Year([date]) * 12 + Date.Month([date]))
    - (
    Date.Year(Date.From(DateTime.LocalNow())) * 12
    + Date.Month(Date.From(DateTime.LocalNow()))
    ), Int64.Type),
    #"Added Week offset" = Table.AddColumn(#"Add MOnth offset", "Week Offset", each ((Duration.Days(
    Date.StartOfWeek([date]) - Date.StartOfWeek(Date.From(DateTime.LocalNow() + #duration(2,12,0,0))) )
    )/7), Int64.Type),
    #"Transform columns" = Table.TransformColumnTypes(#"Added Week offset", {{"project.name", type text}, {"project.code", type text}, {"task.id", type text}, {"task.name", type text}, {"Category", type text}}),
    #"Replaced null values" = Table.ReplaceValue(#"Transform columns", null, 0, Replacer.ReplaceValue, {"billable_rate", "Days"}),
    #"Changed Type" = Table.TransformColumnTypes(#"Replaced null values", {{"project.id", type text}, {"hrc_costperday", type number}, {"hrc_basecostperday", type number}, {"hrc_internalrate", type number}, {"hrc_standardrate", type number}}),
    #"merge Projects" = Table.NestedJoin(#"Changed Type", {"project.id"}, projects, {"id"}, "projects", JoinKind.LeftOuter),
    #"Expanded projects" = Table.ExpandTableColumn(#"merge Projects", "projects", {"is_fixed_fee", "is_active"}, {"project.is_fixed_fee", "Harvest Project Is Active"}),
    #"Project Status" = Table.AddColumn(#"Expanded projects", "Harvest Project Status", each if [Harvest Project Is Active] = true
    then "Active"
    else "Archived"),
    #"Changed column type 1" = Table.TransformColumnTypes(#"Project Status", {{"Harvest Project Status", type text}}),
    #"Billable T&M" = Table.AddColumn(#"Changed column type 1", "Billable T&M", each if [billable] and not [project.is_fixed_fee] then true else false),
    #"Changed Type1" = Table.TransformColumnTypes(#"Billable T&M", {{"Billable T&M", type logical}}),
    #"Added custom" = Table.TransformColumnTypes(Table.AddColumn(#"Changed Type1", "exchange_rate_key", each [Client Currency] & "-" & [Month]), {{"exchange_rate_key", type text}}),
    #"Merged queries" = Table.NestedJoin(#"Added custom", {"exchange_rate_key"}, exchange_rates, {"Key"}, "exchange_rates", JoinKind.LeftOuter),
    #"Expanded exchange_rates" = Table.ExpandTableColumn(#"Merged queries", "exchange_rates", {"Rate"}, {"Client Exchange Rate"}),
    #"Removed columns" = Table.RemoveColumns(#"Expanded exchange_rates", {"exchange_rate_key"}),
    #"Column Revenue" = Table.AddColumn(#"Removed columns", "Revenue", each if [#"Billable T&M"] then [billable_rate] * [hours] * [Client Exchange Rate] else 0),
    #"Changed column type" = Table.TransformColumnTypes(#"Column Revenue", {{"Revenue", type number}}),
    Consumption = Table.AddColumn(#"Changed column type", "Consumption", each if [billable] then [billable_rate] * [hours] else 0, type number),
    RatePerDay = Table.AddColumn(Consumption, "Rate per day", each [billable_rate] * 8, type number),
    #"consultant currency key" = Table.TransformColumnTypes(Table.AddColumn(RatePerDay, "consultant_currency_key", each [hrc_employee_currency] & "-" & [Month]), {{"consultant_currency_key", type text}}),
    #"Lookup exchange rate" = Table.NestedJoin(#"consultant currency key", {"consultant_currency_key"}, exchange_rates, {"Key"}, "exchange_rates", JoinKind.LeftOuter),
    #"Expand: Employee Exchange Rate" = Table.ExpandTableColumn(#"Lookup exchange rate", "exchange_rates", {"Rate"}, {"employee_exchange_rate"}),
    hrc_costperday_local_currency = Table.RenameColumns(#"Expand: Employee Exchange Rate", {{"hrc_costperday", "hrc_costperday_local_currency"}}),
    #"Added custom 1" = Table.AddColumn(hrc_costperday_local_currency, "hrc_costperday", each [hrc_costperday_local_currency] * [employee_exchange_rate]),
    Cost = Table.AddColumn(#"Added custom 1", "Cost", each [hrc_costperday] * [hours] / 8, type number),
    #"Baste Cost" = Table.AddColumn(Cost, "Base Cost", each [hrc_basecostperday] * [Days], type number),
    #"Changed Type2" = Table.TransformColumnTypes(#"Baste Cost", {{"hrc_basecostperday", type number}, {"hrc_leaveprovisionrate", type number}}),
    Overlap = Table.TransformColumnTypes(Table.AddColumn(#"Changed Type2", "Overlap", each if [date] < CutoffDate then "FALSE" else "TRUE"), {{"Overlap", type text}}),
    #"Final Hide" = Table.RemoveColumns(Overlap, {"id", "is_locked", "is_closed", "is_billed", "budgeted", "user.name", "task.id", "hrc_consultantsid", "hrc_consultanttype",  "hrc_utilisation", "hrc_practice(hrc_practice)", "user.id"}),
    #"Final Rename" = Table.RenameColumns(#"Final Hide", {{"date", "Date"}, {"hours", "Hours"}, {"notes", "Notes"}, {"billable", "Billable"}, {"billable_rate", "Hourly Rate"}, {"client.id", "Client ID"}, {"client.name", "Client"}, {"project.id", "Project ID"}, {"project.name", "Project"}, {"hrc_consultanttypename", "Employment Type"}, {"Consultant Name", "Consultant"}, {"hrc_costperday", "Cost per day"}, {"task.name", "Task"}, {"hrc_practicename", "Consulant's Practice"}, {"Rate per day", "Daily Rate"}, {"project.is_fixed_fee", "Fixed Price Project"}, {"hrc_basecostperday", "Base Cost Per Day"}, {"hrc_consultant_id", "Consultant ID"}, {"hrc_internalrate", "Manual Internal Rate"}, {"hrc_standardrate", "Old Standard Rate"}, {"project.code", "Short Code"}}),
    #"Final Type Change" = Table.TransformColumnTypes(#"Final Rename", {{"Project ID", type text}, {"Project", type text}, {"Task", type text}, {"Category", type text}, {"Cost per day", type number}, {"Consulant's Practice", type text}, {"Base Cost Per Day", type number}, {"Manual Internal Rate", type number}, {"Old Standard Rate", type number}, {"Revenue", type number}}),
    #"Reordered Columns" = Table.ReorderColumns(#"Final Type Change", {"Date", "Month", "Month Offset", "Week", "Week Offset", "Consultant ID", "Consultant", "Employment Type", "Consulant's Practice", "Base Cost Per Day", "Base Cost", "Cost per day", "Cost", "Client ID", "Client", "Project ID", "Project", "Task", "Fixed Price Project", "Billable", "Project's Practice", "Billable T&M", "Notes", "Days", "Hours", "Hourly Rate", "Daily Rate", "Manual Internal Rate", "Revenue", "Category", "Overlap"}),
    #"DataSource Column" = Table.AddColumn(#"Reordered Columns", "DataSource", each "Timesheets", type text),
    #"Changed Type3" = Table.TransformColumnTypes(#"DataSource Column", {{"hrc_percentageoncost", type number}, {"hrc_fixedoncost", type number}, {"hrc_workerscomp", type number}, {"hrc_payrolltax", type number}, {"hrc_contractordailyrate", type number}}),
    #"Transform columns2" = Table.TransformColumnTypes(#"Changed Type3", {{"hrc_rolename", type text}, {"Overlap", type text}}),
    #"Removed Currency Fields" = Table.RemoveColumns(#"Transform columns2", {"Client Currency", "Client Exchange Rate", "consultant_currency_key", "employee_exchange_rate", "hrc_costperday_local_currency"})
in
    #"Removed Currency Fields"