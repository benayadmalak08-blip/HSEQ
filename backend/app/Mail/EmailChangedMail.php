<?php

namespace App\Mail;

use App\Models\User;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

/**
 * رسالة تغيير البريد الإلكتروني للحساب: تنبعت للبريد الجديد (تأكيد) وللقديم (تنبيه أمني)
 * $toOld = true ← النسخة اللي تمشي للبريد القديم
 */
class EmailChangedMail extends Mailable
{
    use Queueable, SerializesModels;

     // $byAdmin = false ← الموظف غيّره بنفسه من الإعدادات
    public function __construct(public User $user, public string $oldEmail, public bool $toOld, public bool $byAdmin = true) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: 'تغيير البريد الإلكتروني لحسابك في نظام HSEQ');
    }

    public function content(): Content
    {
        return new Content(view: 'emails.email_changed');
    }
}