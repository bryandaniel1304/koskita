<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Article;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class AdminArticleController extends Controller
{
    /** Batas ukuran gambar sampul (UC-21), dalam kilobyte = 2 MB. */
    public const COVER_MAX_KB = 2048;

    public function index()
    {
        $articles = Article::latest()->paginate(20);

        return view('admin.articles.index', compact('articles'));
    }

    public function create()
    {
        return view('admin.articles.create');
    }

    public function store(Request $request)
    {
        $validated = $this->validated($request);

        $validated['slug'] = $this->uniqueSlug($validated['title']);
        $validated['author_id'] = Auth::id();
        $validated['published_at'] = $request->boolean('publish_now') ? now() : null;

        if ($request->hasFile('cover_image')) {
            $validated['cover_image_url'] = $this->storeCover($request);
        }

        Article::create($validated);

        return redirect()->route('admin.articles.index')->with('success', 'Artikel berhasil dibuat.');
    }

    public function edit($id)
    {
        $article = Article::findOrFail($id);

        return view('admin.articles.edit', compact('article'));
    }

    public function update(Request $request, $id)
    {
        $article = Article::findOrFail($id);
        $validated = $this->validated($request, $article->id);

        if ($validated['title'] !== $article->title) {
            $validated['slug'] = $this->uniqueSlug($validated['title'], $article->id);
        }

        if ($request->boolean('publish_now') && !$article->published_at) {
            $validated['published_at'] = now();
        } elseif (!$request->boolean('publish_now')) {
            $validated['published_at'] = null;
        }

        if ($request->hasFile('cover_image')) {
            $this->deleteStoredCover($article->cover_image_url);
            $validated['cover_image_url'] = $this->storeCover($request);
        } elseif (($validated['cover_image_url'] ?? null) !== $article->cover_image_url) {
            $this->deleteStoredCover($article->cover_image_url);
        }

        $article->update($validated);

        return redirect()->route('admin.articles.index')->with('success', 'Artikel berhasil diperbarui.');
    }

    public function destroy($id)
    {
        $article = Article::findOrFail($id);
        $this->deleteStoredCover($article->cover_image_url);
        $article->delete();

        return redirect()->route('admin.articles.index')->with('success', 'Artikel berhasil dihapus.');
    }

    /**
     * UC-21: judul artikel harus unik (alamat tautannya diturunkan dari
     * judul), dan gambar sampul yang diunggah dibatasi ukurannya. Sampul
     * boleh juga berupa alamat gambar dari luar (opsional).
     */
    protected function validated(Request $request, $ignoreId = null): array
    {
        $validated = $request->validate([
            'title' => ['required', 'string', 'max:255', Rule::unique('articles', 'title')->ignore($ignoreId)],
            'excerpt' => 'required|string|max:300',
            'body' => 'required|string',
            'cover_image_url' => 'nullable|url|max:2048',
            'cover_image' => 'nullable|image|mimes:jpeg,jpg,png,webp|max:' . self::COVER_MAX_KB,
        ], [
            'title.required' => 'Judul artikel wajib diisi.',
            'title.unique' => 'Judul artikel sudah dipakai artikel lain. Gunakan judul yang berbeda.',
            'cover_image.image' => 'Gambar sampul harus berupa berkas gambar.',
            'cover_image.mimes' => 'Gambar sampul harus berformat JPG, PNG, atau WEBP.',
            'cover_image.max' => 'Ukuran gambar sampul maksimal 2 MB.',
            'cover_image.uploaded' => 'Gambar sampul gagal diunggah. Pastikan ukurannya maksimal 2 MB.',
        ]);

        unset($validated['cover_image']);

        return $validated;
    }

    protected function storeCover(Request $request): string
    {
        $path = $request->file('cover_image')->store('articles', 'public');

        return Storage::disk('public')->url($path);
    }

    /** Hapus berkas sampul lama bila berkas itu hasil unggahan ke server ini. */
    protected function deleteStoredCover(?string $url): void
    {
        $prefix = Storage::disk('public')->url('articles/');
        if ($url && str_starts_with($url, $prefix)) {
            Storage::disk('public')->delete('articles/' . substr($url, strlen($prefix)));
        }
    }

    protected function uniqueSlug(string $title, $ignoreId = null): string
    {
        $base = Str::slug($title);
        $slug = $base;
        $i = 1;
        while (Article::where('slug', $slug)->when($ignoreId, fn ($q) => $q->where('id', '!=', $ignoreId))->exists()) {
            $slug = $base . '-' . (++$i);
        }

        return $slug;
    }
}
