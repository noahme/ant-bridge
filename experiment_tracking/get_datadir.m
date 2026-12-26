function datadir = get_datadir()
url = 'LINK';
datadir = '../data';

if ~isfolder(datadir)
    error('get_datadir:notFound', ...
        'Folder not found: %s\nThe analyzed data are available for download at: %s', ...
        datadir, url);
end
end