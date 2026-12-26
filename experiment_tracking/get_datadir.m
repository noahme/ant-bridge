function datadir = get_datadir()
url = 'https://doi.org/10.5281/zenodo.25662370';
datadir = '../data';

if ~isfolder(datadir)
    error('get_datadir:notFound', ...
        'Folder not found: %s\nThe analyzed data are available for download at: %s', ...
        datadir, url);
end
end