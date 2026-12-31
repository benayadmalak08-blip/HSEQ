<?php

// Messages for importing previous Excel registers (UC-23) and adding previous PDF reports (UC-24)
return [
    'not_xlsx' => 'The file is not .xlsx. Open it in Excel, save it as “Excel Workbook (.xlsx)” and upload it again.',
    'no_header' => 'The header row was not found. The file must have the Date and Type (Event Type) columns.',
    'missing_columns' => 'Required columns are missing from the file: :cols',
    'empty' => 'The file has no rows.',
    'expired' => 'The check has expired. Upload the file again.',
    'has_errors' => 'Cannot import: :n row(s) need manual correction. Download them, fix them in the file and upload it again.',
    'needs_accept' => ':n row(s) have a suggested correction. Accept the corrections first.',
    'nothing' => 'All rows already exist in the system; nothing to import.',
    'done' => ':n case(s) imported.',

    'sn_bad' => 'The row number (S/N) is empty or invalid.',
    'sn_repeated' => 'The same number is repeated in row :row of the file.',
    'type_bad' => 'Unknown event type “:v”. Allowed: UA, UC or NM.',
    'type_incident' => 'Incidents are not imported from this register because they need incident details. Record them in the system.',
    'date_bad' => 'Invalid date “:v”.',
    'date_future' => 'The date :v is in the future.',
    'date_year' => 'The date :v is outside the register year :y.',
    'desc_missing' => 'The Brief Description is empty.',
    'open_bad' => 'Unknown status “:v”. Allowed: Open or Closed.',
    'closed_before' => 'The closing date :v is before the event date.',
    'open_needs_dept' => 'An open case needs a known Responsible Department.',
    'open_needs_due' => 'An open case needs an estimated closing date.',
    'open_needs_action' => 'An open case needs the Corrective Action.',
    'site_other' => 'The field in the file “:v” is not the chosen field.',
    'fix_scale' => 'The value must be from 1 to 5; left empty.',
    'fix_year' => 'The date is changed to the register year :y.',
    'fix_closed_year' => 'The closing date is changed to the event year.',
    'fix_match' => 'Closest value in the list.',
    'fix_many' => 'More than one value; the first is used.',
    'fix_unknown' => 'Not in the list; left empty.',

    'col_error' => 'What to correct',
    'errors_sheet' => 'Rows to correct',

    'pdf_only' => 'Only PDF files are accepted.',
    'legacy_done' => 'The report was added to the archive.',
];