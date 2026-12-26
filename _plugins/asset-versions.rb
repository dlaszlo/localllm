# Keep each page in sync with its styles, scripts and search index on GitHub Pages.
require 'digest'

Jekyll::Hooks.register :site, :post_render do |site|
  versions = {}
  site.each_site_file do |file|
    next unless file.url.match?(%r{\A/assets/(?:css|js)/.+\.(?:css|js|json)\z})

    bytes = file.is_a?(Jekyll::StaticFile) ? File.binread(file.path) : file.output
    url = site.config['baseurl'].to_s + file.url
    versions[url] = "#{url}?v=#{Digest::SHA256.hexdigest(bytes)[0, 12]}"
  end

  site.each_site_file do |page|
    next unless page.respond_to?(:output) && page.output_ext == '.html'

    page.output = page.output.gsub(%r{(?<=["'])/[^"'\s]+\.(?:css|js|json)(?=["'])}) do |url|
      versions.fetch(url, url)
    end
  end
end
