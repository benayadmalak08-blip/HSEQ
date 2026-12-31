<?php

namespace App\Mail;

use App\Models\User;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

// رسالة لصاحب الحساب لما مدير النظام يفعّل حسابه أو يعطّله
class AccountStatusMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public User $user, public bool $active) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: $this->active
            ? 'تفعيل حسابك في نظام HSEQ'
            : 'تعطيل حسابك في نظام HSEQ');
    }

    public function content(): Content
    {
        return new Content(view: 'emails.account_status');
    }
}