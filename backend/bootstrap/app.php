<?php

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        $middleware->alias([
            'admin' => \App\Http\Middleware\AdminOnly::class,
            'role'  => \App\Http\Middleware\RoleOnly::class,
        ]);
                // لغة الخادم حسب ?lang أو الهيدر X-Lang (ar أو en)، وأسماء البنود بنفس اللغة
        $middleware->api(prepend: [
            \App\Http\Middleware\SetLocale::class,
            \App\Http\Middleware\TranslateLabels::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions) {
        //
    })->create();