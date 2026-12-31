<?php

namespace App\Mail;

use App\Models\User;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

// رمز تأكيد البريد الجديد: الموظف يغيّر بريده من الإعدادات
class EmailVerifyCodeMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public User $user, public string $newEmail, public string $code, public int $minutes) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'رمز تأكيد البريد الإلكتروني الجديد – نظام HSEQ');
    }

    public function content(): Content
    {
        return new Content(view: 'emails.email_verify');
    }
}