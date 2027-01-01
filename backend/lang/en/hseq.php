<?php

// System-specific server messages
return [
    'no_permission'     => 'You do not have permission for this action.',
    'admin_only'        => 'This page is for the system admin only.',
    'duplicate_client'  => 'This report ID is already in use.',
    'future_event'      => 'The event date and time cannot be in the future.',
    'device_registered' => 'Device registered for notifications.',

    // Sign-in and account
    'auth_locked'       => 'Sign-in is temporarily locked after repeated failed attempts. Try again in :minutes minutes.',
    'auth_failed'       => 'Employee number or password is incorrect.',
    'auth_inactive'     => 'This account is disabled. Contact the system admin.',
    // Changing the email from Settings (by the user)
    'email_wrong_password' => 'The current password is incorrect.',
    'email_same'           => 'This is already your email.',
    'email_taken'          => 'This email is used by another account.',
    'email_send_failed'    => 'Could not send the code to the new email. Check it and try again.',
    'email_code_sent'      => 'We sent a 6-digit code to :email.',
    'email_code_wrong'     => 'The code is incorrect.',
    'email_code_expired'   => 'The code expired or too many attempts were made. Request a new code.',
    'email_changed'        => 'Your email was changed.',
    'password_wrong'    => 'The current password is incorrect.',
    'password_changed'  => 'Password changed.',
    'logged_out'        => 'Signed out.',

    // Weekly report
    'week_future'          => 'You cannot open a report for a week that has not started yet.',
    'activities_required'  => 'Fill in the HSEQ activities section before submitting.',
    'late_reason_required' => 'The report is past its due date. Enter the reason for the delay before submitting.',
    'report_locked'        => 'This report has been submitted and can only be edited if it is returned to you.',
    'report_exists'        => 'A report already exists for this week. Open it instead of creating a new one.',
    'chat_forbidden'       => 'You cannot write in this chat right now; you can only read it.',
    'month_not_ended'      => 'You cannot create the monthly report before the month ends.',
    'monthly_invalid'      => 'Some figures are invalid or empty. Fix the marked cells, then submit.',
    'monthly_flags'        => 'Some figures are unusual. Enter a reason for each one before submitting.',
    'case_not_returned'    => 'This report has not been returned to you, so it cannot be edited.',
    'case_type_locked'     => 'The report type cannot be changed when resubmitting.',
    'photos_max'           => 'A report can have at most 5 photos.',
    'action_not_open'      => 'This action cannot be confirmed: the report is not in execution or the action is not open.',

    // Site coordinator review
    'not_in_review'          => 'This item is not awaiting your review.',
    'return_reason_required' => 'A return reason is required.',

    // Consolidated reports
    'cw_not_ended' => 'The week has not ended yet. The consolidated report is created after the week ends.',
    'cm_not_ended' => 'The month has not ended yet. The consolidated monthly report is created after the month ends.',

    // Case registry (FR-88 to FR-90)
    'registry_empty' => 'No reports match the search, so no file was created.',
    'registry' => [
        'sheet'  => 'Case Registry',
        'yes'    => 'Yes',
        'col'    => [
            'ref' => 'No.', 'date' => 'Date', 'time' => 'Time', 'site' => 'Field', 'type' => 'Type',
            'domain' => 'Domain', 'title' => 'Title', 'description' => 'Description', 'event_site' => 'Event site',
            'location' => 'Location in field', 'golden_rule' => 'Golden rule', 'department' => 'Concerned department',
            'likelihood' => 'Likelihood', 'severity' => 'Severity', 'score' => 'Risk score', 'risk' => 'Risk level',
            'stage' => 'Stage', 'status' => 'Status', 'actions' => 'Actions', 'imported' => 'Imported',
            'equipment' => 'Equipment', 'contractor' => 'Contractor name', 'activity' => 'Activity', 'event_dept' => 'Event department',
            'outcome' => 'Potential outcome', 'action' => 'Corrective action', 'due' => 'Estimated closing date', 'closed_on' => 'Closing date',
        ],
        'domain' => ['Safety' => 'Safety', 'Health' => 'Health', 'Environment' => 'Environment'],
        'risk'   => ['Low' => 'Low', 'Medium' => 'Medium', 'High' => 'High'],
        'status' => ['open' => 'Open', 'closed' => 'Closed'],
        'stage'  => [
            'HQReview' => 'Under HQ review', 'HQConfirm' => 'Awaiting confirmation', 'MonitorApproval' => 'Awaiting monitor approval',
            'ManagerApproval' => 'Awaiting manager approval', 'InExecution' => 'Approved – in execution', 'Closed' => 'Closed',
        ],
    ],

    'action_not_awaiting' => 'This action is not awaiting closure by the manager.',
    'pdf_failed'          => 'Could not create the PDF file. Try exporting as Word.',
    'export_failed'       => 'Could not create the file. Please try again.',

    // Monthly figures (FR-65 to FR-68)
    'figures_empty' => 'No approved figures for this selection, so no file was created.',
    'figures' => [
        'sheet'          => 'Monthly Figures',
        'item'           => 'Item',
        'total'          => 'Total',
        'months_missing' => ':n months missing',
        'partial_note'   => 'Partial total: no approved report for :missing.',
    ],

    'invalid_kpi'         => 'Unknown indicator.',
    'already_claimed'     => 'This report was claimed by :name, so you cannot work on it.',
    'claim_first'         => 'Claim the report before reviewing it.',
    'no_actions_required' => 'This report has no actions: mark it as “No further action required” before forwarding.',

    // Quality
    'quality_not_returned' => 'This item has not been returned to you, so it cannot be edited.',
    'audit_closed'         => 'This audit is closed; a new nonconformity cannot be recorded on it.',
    'ncr_not_in_execution' => 'The action cannot be closed before the department manager approves the nonconformity.',
    'proof_required'       => 'Attach a proof photo to close the action.',
    'ncr_late_reason'      => 'The nonconformity is past its due date. Enter the reason for the delay.',
    'quality_attrs' => [
        'classification' => 'classification', 'location' => 'location', 'equipment_tag' => 'equipment tag',
        'discipline' => 'audit discipline',
        'auditee' => 'audited party',
        'preventive_action' => 'preventive action',
        'type' => 'audit type', 'topic' => 'topic', 'team' => 'audit team',
        'audit_date' => 'audit date', 'result' => 'result', 'title' => 'title',
        'description' => 'description', 'corrective_action' => 'corrective action',
        'department_id' => 'responsible department', 'nc_date' => 'nonconformity date',
        'due_date' => 'due date', 'what_was_done' => 'what was done',
        'photo' => 'proof photo', 'late_reason' => 'delay reason', 'reason' => 'return reason',
    ],
];