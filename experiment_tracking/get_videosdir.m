function datadir = get_videosdir()
url = 'LINK';
datadir = '../experiment_videos';

if ~isfolder(datadir)
    error('get_datadir:notFound', ...
        'Folder not found: %s\nThe experiment videos are available for download at: %s', ...
        datadir, url);
end
end