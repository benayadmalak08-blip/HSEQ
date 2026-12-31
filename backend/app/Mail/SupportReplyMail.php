<?php

namespace App\Mail;

use App\Models\User;
use Illuminate\Bus\Queueable;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

// للموظف: رد مدير النظام على طلب المساعدة (لبريده المسجّل)
class SupportReplyMail extends Mailable
{
    use Queueable, SerializesModels;

    public function __construct(public User $user, public string $ref, public string $reply) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: "رد على طلب المساعدة {$this->ref} — نظام HSEQ");
    }

    public function content(): Content
    {
        return new Content(view: 'emails.support_reply');
    }
}