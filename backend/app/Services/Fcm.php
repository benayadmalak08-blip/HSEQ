<?php

namespace App\Services;

use Google\Auth\Credentials\ServiceAccountCredentials;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class Fcm
{
    private const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

    // يرسل إشعارًا لجهاز واحد؛ أي فشل لا يوقف العملية الأصلية
    public function send(string $token, string $title, string $body, array $data = []): void
    {
        $path = config('services.fcm.credentials');
        if (! $path || ! is_file($path)) {
            Log::warning('FCM: ملف مفتاح الخادم غير موجود', ['path' => $path]);
            return;
        }

        try {
            $url = 'https://fcm.googleapis.com/v1/projects/' . config('services.fcm.project_id') . '/messages:send';

            $res = Http::withToken($this->accessToken($path))
                ->timeout(10)
                ->post($url, [
                    'message' => [
                        'token'        => $token,
                        'notification' => ['title' => $title, 'body' => $body],
                        'data'         => array_map('strval', $data),
                        'android'      => ['priority' => 'high'],
                    ],
                ]);

            // الجهاز لم يعد مسجّلًا: نمسح رمزه حتى لا نرسل له مرة أخرى
            if ($res->status() === 404 || str_contains($res->body(), 'UNREGISTERED')) {
                DB::table('users')->where('fcm_token', $token)->update(['fcm_token' => null]);
            } elseif ($res->failed()) {
                Log::warning('FCM: فشل الإرسال', ['status' => $res->status(), 'body' => $res->body()]);
            }
        } catch (Throwable $e) {
            Log::warning('FCM: ' . $e->getMessage());
        }
    }

    // رمز دخول Google صالح ساعة؛ نحفظه 50 دقيقة حتى لا نطلبه مع كل إشعار
    private function accessToken(string $path): string
    {
        return Cache::remember('fcm_access_token', now()->addMinutes(50), function () use ($path) {
            $creds = new ServiceAccountCredentials(self::SCOPE, $path);

            return $creds->fetchAuthToken()['access_token'];
        });
    }
}