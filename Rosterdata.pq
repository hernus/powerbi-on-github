let
    Today = Date.From(DateTime.LocalNow() + #duration(2,12,0,0)),
    StartOfWeek = Date.StartOfWeek(Today, Day.Monday),
    StartOfMonth = Date.StartOfMonth(Today),
    CutoffDate = if StartOfWeek > StartOfMonth then StartOfWeek else StartOfMonth,
    Source = roster_entries,
    #"Rename hrc_practicename" = Table.RenameColumns(Source, {{"hrc_practicename", "Consulant's Practice"}}),
    #"Changed Type" = Table.TransformColumnTypes(#"Rename hrc_practicename", {{"date", type date}}),
    #"Renamed Columns1" = Table.RenameColumns(#"Changed Type", {{"date", "Date"}, {"project", "ProjectShortCode"}}),
    #"Filtered Rows1" = Table.SelectRows(#"Renamed Columns1", each [Date] <> null),
    #"Changed Type1" = Table.TransformColumnTypes(#"Filtered Rows1", {{"hours", Int64.Type}}),
    #"Added Custom" = Table.AddColumn(#"Changed Type1", "Value ", each [hours] / 8),
    #"Changed Type2" = Table.TransformColumnTypes(#"Added Custom", {{"Value ", type number}}),
    #"Reordered Columns1" = Table.ReorderColumns(#"Changed Type2", {"hrc_harvestid", "Person ID", "Consultant Name", "Date", "ProjectShortCode", "Value ", "prob", "hours"}),
    #"Renamed Columns2" = Table.RenameColumns(#"Reordered Columns1", {{"prob", "Prob"}}),
    #"Replaced Value" = Table.ReplaceValue(#"Renamed Columns2", "000", "0", Replacer.ReplaceText, {"Prob"}),
    #"Removed Columns" = Table.RemoveColumns(#"Replaced Value", {"hours"}),
    #"StartOfWeek column" = Table.AddColumn(#"Removed Columns", "WeekOf", each Date.StartOfWeek([Date]), type date),
    #"Month Column" = Table.AddColumn(#"StartOfWeek column", "Month", each Text.Combine({
    Date.ToText([Date], "yyyy"),
    "-",
    Date.ToText([Date],"MM")
    })),
    #"Month Offset" = Table.AddColumn(#"Month Column", "Month Offset", each (Date.Year([Date]) * 12 + Date.Month([Date]))
    - (
    Date.Year(Date.From(DateTime.LocalNow())) * 12
    + Date.Month(Date.From(DateTime.LocalNow()))
    ), Int64.Type),
    #"merge Harvest Project" = Table.NestedJoin(#"Month Offset", {"ProjectShortCode"}, projects, {"Short Code"}, "projects", JoinKind.Inner),
    #"Expanded projects" = Table.ExpandTableColumn(#"merge Harvest Project", "projects", {"client.id", "client.name", "id", "is_fixed_fee", "name", "is_active", "client.currency"}, {"project.client.id", "project.client.name", "project.id", "project.is_fixed_fee", "project.name", "Harvest Project Is Active", "Client Currency"}),
    #"change type of Client Currency" = Table.TransformColumnTypes(#"Expanded projects", {{"Client Currency", type text}}),
    #"Rename Fixed Price Project" = Table.RenameColumns(#"change type of Client Currency",{"project.is_fixed_fee", "Fixed Price Project"}),
    #"Client Currency Key" = Table.TransformColumnTypes(Table.AddColumn(#"Rename Fixed Price Project", "CurrencyKey", each [Client Currency] & "-" & [Month]), {{"CurrencyKey", type text}}),
    #"Merged currency exchange rates" = Table.NestedJoin(#"Client Currency Key", {"CurrencyKey"}, exchange_rates, {"Key"}, "exchange_rates", JoinKind.LeftOuter),
    #"Client Exchange Rate: Expanded exchange_rates" = Table.ExpandTableColumn(#"Merged currency exchange rates", "exchange_rates", {"Rate"}, {"Client Exchange Rate"}),
    #"Removed columns 2" = Table.RemoveColumns(#"Client Exchange Rate: Expanded exchange_rates", {"CurrencyKey"}),
    #"Project Status Column" = Table.AddColumn(#"Removed columns 2", "Harvest Project Status", each if [Harvest Project Is Active] = true
    then "Active"
    else "Archived"),
    ConsultantCurrencyKey = Table.TransformColumnTypes(Table.AddColumn(#"Project Status Column", "consultant_currency_key", each [hrc_currency] & "-" & [Month]), {{"consultant_currency_key", type text}}),
    #"Merge, Currency Key" = Table.NestedJoin(ConsultantCurrencyKey, {"consultant_currency_key"}, exchange_rates, {"Key"}, "exchange_rates", JoinKind.LeftOuter),
    #"Consultant Currency Key, Expanded exchange_rates" = Table.ExpandTableColumn(#"Merge, Currency Key", "exchange_rates", {"Rate"}, {"consultant_exchange_rate"}),
    #"Removed columns 3" = Table.RemoveColumns(#"Consultant Currency Key, Expanded exchange_rates", {"consultant_currency_key"}),
    #"Changed column type" = Table.TransformColumnTypes(#"Removed columns 3", {{"Harvest Project Status", type text}}),
    #"merge hrc_project" = Table.NestedJoin(#"Changed column type", {"project.id"}, hrc_project, {"Harvest ID"}, "hrc_project", JoinKind.LeftOuter),
    #"Expanded hrc_project1" = Table.ExpandTableColumn(#"merge hrc_project", "hrc_project", {"hrc_projectid", "Project", "hrc_practicename"}, {"hrc_projectid", "Project", "hrc_practicename"}),
    #"Renamed Columns4" = Table.RenameColumns(#"Expanded hrc_project1", {{"hrc_practicename", "Project Practice"}}),
    hrc_rate_key = Table.AddColumn(#"Renamed Columns4", "hrc_rate_key", each [hrc_consultantsid] & [hrc_projectid]),
    #"merge hrc_projectassignment" = Table.NestedJoin(hrc_rate_key, {"hrc_rate_key"}, hrc_projectassignment, {"key"}, "hrc_projectassignment", JoinKind.LeftOuter),
    #"Expanded hrc_projectassignment" = Table.ExpandTableColumn(#"merge hrc_projectassignment", "hrc_projectassignment", {"hrc_rate"}, {"hrc_rate"}),
    #"Changed Type22" = Table.TransformColumnTypes(#"Expanded hrc_projectassignment", {{"hrc_rate", type number}}),
    #"Replaced Value22" = Table.ReplaceValue(#"Changed Type22", null, 0, Replacer.ReplaceValue, {"hrc_rate"}),
    #"Renamed Columns12" = Table.RenameColumns(#"Replaced Value22", {{"hrc_rate", "Roster Rate"}}),
    #"rename Person ID to hrc_consultant_id" = Table.RenameColumns(#"Renamed Columns12", {{"Person ID", "hrc_consultant_id"}}),
    #"Changed Type23" = Table.TransformColumnTypes(#"rename Person ID to hrc_consultant_id", {{"hrc_consultant_id", type text}}),
    #"Renamed Columns3" = Table.RenameColumns(#"Changed Type23", {{"Value ", "Days"}}),
    #"Removed Columns2" = Table.RemoveColumns(#"Renamed Columns3", {"WeekOf"}),
    #"Raname date" = Table.RenameColumns(#"Removed Columns2", {{"Date", "date"}}),
    #"Colum Week" = Table.AddColumn(#"Raname date", "Week", each (Date.ToText(Date.StartOfWeek([date]),"YYYY-MM-DD")), type text),
    #"Week of" = Table.AddColumn(#"Colum Week", "Week of", each Date.StartOfWeek([date]), type date),
    #"Week Offset" = Table.AddColumn(#"Week of", "Week Offset", each ((Duration.Days(
    Date.StartOfWeek([date]) - Date.StartOfWeek(Date.From(DateTime.LocalNow() + #duration(2,12,0,0))) )
    )/7)),
    #"Rate Lookup Key" = Table.AddColumn(#"Week Offset", "rate_lookup_key", each [ProjectShortCode] & "-" & [hrc_consultant_id]),
    #"merge User Assignment" = Table.NestedJoin(#"Rate Lookup Key", {"rate_lookup_key"}, user_assignments, {"rate_lookup_key"}, "user_assignments", JoinKind.LeftOuter),
    #"Expanded user_assignments" = Table.ExpandTableColumn(#"merge User Assignment", "user_assignments", {"hourly_rate"}, {"hourly_rate"}),
    Overlap = Table.TransformColumnTypes(Table.AddColumn(#"Expanded user_assignments", "Overlap", each if [date] >= CutoffDate then "FALSE" else "TRUE"), {{"Overlap", type text}}),
    Category = Table.AddColumn(Overlap, "Category", each if [ProjectShortCode] = "NWD" then "NOT-APPLICABLE"
    else if [ProjectShortCode] = "LEAVE" then "LEAVE"
    else if [ProjectShortCode] = "PHOL" then "LEAVE"
    else if [ProjectShortCode] = "INT" then "NON-BILLABLE"
    else if [Prob] = "50" then "PENDING"
    else if [Prob] = "100" or [Prob] = "90" then "BILLABLE"
    else "NON-BILLABLE"),
    #"Filtered Rows11" = Table.SelectRows(Category, each [Category] <> "NOT-APPLICABLE"),
    Task = Table.AddColumn(#"Filtered Rows11", "Task", each if [ProjectShortCode] = "LEAVE" then "Annual Leave" else if [ProjectShortCode] = "PHOL" then "Public Holiday" else ""),
    #"Changed Type7" = Table.TransformColumnTypes(Task, {{"Task", type text}}),
    #"Changed Type11" = Table.TransformColumnTypes(#"Changed Type7", {{"hrc_costperday", type number}, {"Category", type text}, {"hrc_leaveprovisionrate", type number}, {"hrc_contractordailyrate", type number}, {"hrc_payrolltax", type number}, {"hrc_workerscomp", type number}, {"hrc_fixedoncost", type number}, {"hrc_percentageoncost", type number}, {"hrc_basecostperday", type number}, {"hrc_internalrate", type number}, {"hrc_standardrate", type number}, {"hourly_rate", type number}, {"Consulant's Practice", type text}}),
    #"rename costperday to costperday_local_currency" = Table.RenameColumns(#"Changed Type11", {{"hrc_costperday", "hrc_costperday_local_currency"}}),
    cost_per_day = Table.TransformColumnTypes(Table.AddColumn(#"rename costperday to costperday_local_currency", "hrc_costperday", each [hrc_costperday_local_currency] * [consultant_exchange_rate]), {{"hrc_costperday", type number}}),
    Cost = Table.TransformColumnTypes(Table.AddColumn(cost_per_day, "Cost", each [hrc_costperday] * [Days]), {{"Cost", type number}}),
    #"Base Cost" = Table.AddColumn(Cost, "Base Cost", each [hrc_basecostperday] * [Days], type number),
    Rate = Table.AddColumn(#"Base Cost", "Rate", each if [hourly_rate] is null then [Roster Rate] else if [hourly_rate] = 0 then [Roster Rate] else [hourly_rate] * 8),
    #"Changed Type4" = Table.TransformColumnTypes(Rate, {{"Rate", type number}}),
    Revenue = Table.AddColumn(#"Changed Type4", "Revenue", each if [Fixed Price Project] <> true and (
    [Category] = "BILLABLE"
    or [Category] = "PENDING")
    then [Rate] * [Days] * [Client Exchange Rate]
    else 0),
    Consumption = Table.AddColumn(Revenue, "Consumption", each if
    [Category] = "BILLABLE"
    or [Category] = "PENDING"
    then [Rate] * [Days]
    else 0),
    #"Changed Type5" = Table.TransformColumnTypes(Consumption, {{"project.client.id", type text}, {"Consumption", type number}}),
    Hours = Table.AddColumn(#"Changed Type5", "Hours", each [Days] / 8, type number),
    Billable = Table.AddColumn(Hours, "Billable", each if [Category] = "BILLABLE" or [Category] = "PENDING" then true else false),
    #"Type for Billable" = Table.TransformColumnTypes(Billable, {{"Billable", type logical}, {"Fixed Price Project", type logical}}),
    #"Billable T&M" = Table.AddColumn(#"Type for Billable", "Billable T&M", each if [Billable] and ( [Fixed Price Project] = null or  [Fixed Price Project] = false) then true else false),
    #"Changed Type6" = Table.TransformColumnTypes(#"Billable T&M", {{"Billable T&M", type logical}}),
    #"Added Client" = Table.TransformColumnTypes(Table.AddColumn(#"Changed Type6", "Client", each [project.client.name]), {{"Client", type text}}),
    #"Final Rename" = Table.RenameColumns(#"Added Client", {{"hrc_consultant_id", "Consultant ID"}, {"date", "Date"}, {"hourly_rate", "Hourly Rate"}, {"hrc_costperday", "Cost per day"}, {"hrc_consultanttypename", "Employment Type"}, {"Consultant Name", "Consultant"}, {"Rate", "Daily Rate"}, {"project.id", "Project ID"}, {"project.client.id", "Client ID"}, {"hrc_basecostperday", "Base Cost Per Day"}, {"hrc_standardrate", "Old Standard Rate"}, {"hrc_internalrate", "Manual Internal Rate"}, {"Project Practice", "Project's Practice"}, {"ProjectShortCode", "Short Code"}}),
    #"Final Type Change" = Table.TransformColumnTypes(#"Final Rename", {{"Hourly Rate", type number}, {"Project ID", type text}, {"Base Cost Per Day", type number}, {"Month", type text}, {"Manual Internal Rate", type number}, {"Old Standard Rate", type number}, {"Revenue", type number}}),
    #"Reordered Columns11" = Table.ReorderColumns(#"Final Type Change", {"Date", "Month", "Month Offset", "Week", "Week Offset", "Consultant ID", "Consultant", "Employment Type", "Fixed Price Project", "Consulant's Practice", "Base Cost Per Day", "Base Cost", "Cost per day", "Cost", "Client ID", "Client", "Project ID", "Project", "Billable", "Project's Practice", "Days", "Hours", "Hourly Rate", "Daily Rate", "Revenue", "Category", "Overlap", "Billable T&M"}),
    #"added column Source" = Table.AddColumn(#"Reordered Columns11", "DataSource", each "Roster", type text),
    #"Changed Type9" = Table.TransformColumnTypes(#"added column Source", {{"hrc_contractordailyrate", type number}, {"hrc_payrolltax", type number}, {"hrc_workerscomp", type number}, {"hrc_fixedoncost", type number}, {"hrc_percentageoncost", type number}}),
    #"Removed Columns1" = Table.RemoveColumns(#"Changed Type9", {"hrc_rate_key", "hrc_projectid"}),
    #"Reordered Columns2" = Table.ReorderColumns(#"Removed Columns1", {"hrc_harvestid", "hrc_consultantsid", "Date", "hrc_consultanttype", "Month", "hrc_utilisation", "Month Offset", "Week", "Short Code", "Week Offset", "Prob", "Consultant ID", "Consultant", "Employment Type", "Fixed Price Project", "Consulant's Practice", "Base Cost Per Day", "Base Cost", "Cost per day", "Week of", "Cost", "Client ID", "Client", "Project ID", "Project", "Harvest Project Is Active", "Task", "project.client.name", "hrc_contractordailyrate", "hrc_payrolltax", "project.name", "hrc_workerscomp", "hrc_fixedoncost", "Roster Rate", "hrc_percentageoncost", "Billable", "Project's Practice", "rate_lookup_key", "Manual Internal Rate", "Old Standard Rate", "hrc_rolename", "hrc_leaveprovisionrate", "Days", "Hours", "Hourly Rate", "Daily Rate", "Consumption", "Revenue", "Category", "Overlap", "Billable T&M", "DataSource"}),
    #"Changed Type3" = Table.TransformColumnTypes(#"Reordered Columns2", {{"Week Offset", Int64.Type}}),
    #"Transform columns" = Table.TransformColumnTypes(#"Changed Type3", {{"hrc_rolename", type text}, {"Overlap", type text}}),
    #"Transform columns 1" = Table.TransformColumnTypes(#"Transform columns", {{"rate_lookup_key", type text}}),
    #"Removed columns 1" = Table.RemoveColumns(#"Transform columns 1", {"Prob", "Roster Rate", "hrc_consultantsid", "hrc_consultanttype", "hrc_utilisation", "hrc_harvestid", "rate_lookup_key", "project.client.name", "project.name"}),
    #"Remove Currency Fields" = Table.RemoveColumns(#"Removed columns 1", {"Client Exchange Rate", "Client Currency", "consultant_exchange_rate"})
in
    #"Remove Currency Fields"