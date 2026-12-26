import { defineConfig } from 'vite';
import laravel from 'laravel-vite-plugin';

export default defineConfig(({ command }) => ({
    plugins: [
        laravel({
            hotFile: process.env.VITE_HOT_FILE || 'public/hot',
            input: [
                'resources/sass/app.scss',
                'resources/js/app.js',
                'resources/sass/admin/app.scss',
                'resources/js/admin/app.js',
            ],
            refresh: true,
        }),
    ],

    ...(command === 'serve' ? {
        server: {
            host: '0.0.0.0',
            port: 5173,
            strictPort: true,
            origin: 'http://localhost:5173',

            cors: {
                origin: [
                    'http://localhost:8000',
                    'http://127.0.0.1:8000',
                ],
            },

            hmr: {
                host: 'localhost',
                clientPort: 5173,
            },

            watch: {
                usePolling: true,
                interval: 500,
            },
        },
    } : {}),
}));
