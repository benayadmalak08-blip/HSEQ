<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DeviceTokenController extends Controller
{
    public function __invoke(Request $request): JsonResponse
    {
        $data = $request->validate([
            'token' => ['required', 'string', 'max:255'],
        ]);
        $user = $request->user();

        DB::transaction(function () use ($data, $user) {
            // هاتف مشترك: نفس الجهاز لا يبقى مسجّلًا لمستخدم آخر
            DB::table('users')
                ->where('fcm_token', $data['token'])
                ->where('id', '!=', $user->id)
                ->update(['fcm_token' => null]);

            DB::table('users')->where('id', $user->id)->update(['fcm_token' => $data['token']]);
        });

        return response()->json(['message' => __('hseq.device_registered')]);
    }
}