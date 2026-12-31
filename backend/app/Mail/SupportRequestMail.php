<?php

namespace App\Mail;

use App\Models\User;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

// لمدير النظام: وصل طلب مساعدة جديد من صفحة الدخول
class SupportRequestMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(
        public string $ref,
        public string $employeeNo,
        public ?User $owner,
        public string $category,
        public string $text,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: "طلب مساعدة جديد {$this->ref} — نظام HSEQ");
    }

    public function content(): Content
    {
        return new Content(view: 'emails.support_request');
    }
}