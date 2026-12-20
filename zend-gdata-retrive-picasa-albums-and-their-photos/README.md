# Read Picasa albums and photos with Zend GData

The 2011 example used Zend GData 1.11.7. The key detail was which ID to carry from the user feed into the album query. I used `gphotoId->text`. The Atom entry ID was a different value.

![Album listing and photo thumbnails from the original Picasa client](zend_gdata_picasa.png)

Picasa Web Albums and the ClientLogin flow have retired. The excerpts assume the old `Zend_Gdata_Photos` service is already available.

```php
$albums = [];
for ($page = $service->getUserFeed(); $page; $page = $page->getNextFeed()) {
    foreach ($page as $entry) {
        $albums[] = ['id' => $entry->gphotoId->text, 'name' => $entry->title->text];
    }
}
```

The original picked `$albums[5]`, which required at least six albums. Pass the ID of the selected album instead. Request a 144-pixel thumbnail and an image limited to 800 pixels. The larger URL therefore needn’t be the original file.

```php
function albumPhotos($service, $albumId) {
    $query = new Zend_Gdata_Photos_AlbumQuery();
    $query->setAlbumId($albumId);
    $query->setThumbsize(144);
    $query->setImgMax(800);
    $photos = [];
    for ($page = $service->getAlbumFeed($query); $page; $page = $page->getNextFeed()) {
        foreach ($page as $photo) {
            $photos[] = [
                'thumbnail' => $photo->mediaGroup->thumbnail[0]->url,
                'fullsize' => $photo->mediaGroup->content[0]->url
            ];
        }
    }
    return $photos;
}
```

I originally nested two loops over the same page. With three photos, that would append nine entries. The corrected code iterates once per page. It also lets a failed request surface instead of silently treating every exception as the end of the feed.
