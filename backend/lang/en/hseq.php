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
   
    // Quality
    'quality_not_returned'    => 'This item has not been returned to you, so it cannot be edited.',
    'audit_closed'            => 'This audit is closed; a new nonconformity cannot be recorded on it.',
    'ncr_not_in_execution'    => 'The action cannot be closed before the department manager approves the nonconformity.',
    'proof_required'          => 'Attach a proof photo to close the action.',
    'ncr_late_reason'         => 'The nonconformity is past its due date. Enter the reason for the delay.',
    'quality_attrs' => [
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