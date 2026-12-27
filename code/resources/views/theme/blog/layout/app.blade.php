<!doctype html>
<html lang="{{ str_replace('_', '-', app()->getLocale()) }}">
@include("theme.blog.layout.head")
<body>
@include("theme.blog.layout.header")
@include("theme.blog.layout.main")
<script src="{{ asset('front/js/remove-soft-hyphens.js') }}"></script>
</body>

</html>
