MRuby::Gem::Specification.new('mruby-scintilla-termbox') do |spec|
  spec.license = 'MIT'
  spec.authors = 'masahino'
  spec.add_dependency 'mruby-scintilla-base', github: 'masahino/mruby-scintilla-base'
  spec.version = '5.6.8'

  def spec.download_scintilla
    return if @scintilla_download_configured

    @scintilla_download_configured = true
    require 'open-uri'
    scintilla_ver = '568'
    scintilla_url = "https://scintilla.org/scintilla#{scintilla_ver}.tgz"
    scintilla_termbox_url = 'https://github.com/masahino/scintilla-termbox'
    termbox_url = 'https://github.com/masahino/termbox_next'
    scintilla_build_root = "#{build_dir}/scintilla-#{scintilla_ver}/"
    scintilla_dir = "#{scintilla_build_root}/scintilla"
    scintilla_a = "#{scintilla_dir}/bin/scintilla.a"
    scintilla_termbox_dir = "#{scintilla_dir}/termbox"
    termbox_dir = "#{scintilla_termbox_dir}/termbox_next"
    scintilla_h = "#{scintilla_dir}/include/Scintilla.h"
    scintilla_termbox_h = "#{scintilla_termbox_dir}/ScintillaTermbox.h"
    termbox_a = "#{termbox_dir}/bin/termbox.a"
    termbox_h = "#{termbox_dir}/src/termbox.h"
    flags = ''
    if RUBY_PLATFORM.downcase =~ /msys|mingw|cygwin/
      flags = '-D_POSIX_C_SOURCE=200809L -D_XOPEN_SOURCE'
    end

    file scintilla_h do
      URI.open(scintilla_url, open_timeout: 10, read_timeout: 30) do |http|
        scintilla_tar = http.read
        FileUtils.mkdir_p scintilla_build_root
        IO.popen("tar xfz - -C #{filename scintilla_build_root}", 'wb') do |f|
          f.write scintilla_tar
        end
        raise "tar failed: #{scintilla_url} (#{$?.exitstatus})" unless $?.success?
      end
      raise "#{scintilla_h} not produced" unless File.exist?(scintilla_h)
    end

    # scintilla-termbox / termbox_next have no tags or releases, so the latest
    # default branch is cloned. rm_rf clears any partial checkout from a prior
    # failed run; sh (argv form) uses no shell and raises on a non-zero exit.
    file scintilla_termbox_h => scintilla_h do
      rm_rf scintilla_termbox_dir
      sh 'git', 'clone', '--depth', '1', scintilla_termbox_url, scintilla_termbox_dir
    end

    file termbox_h => scintilla_termbox_h do
      rm_rf termbox_dir
      sh 'git', 'clone', '--depth', '1', termbox_url, termbox_dir
    end

    file termbox_a => termbox_h do
      sh %((cd #{termbox_dir} && make CC=#{build.cc.command} AR=#{build.archiver.command} FLAGS="#{flags}"))
    end

    debug_option = build.debug_enabled? ? 'DEBUG=1' : ''
    file scintilla_a => [scintilla_h, scintilla_termbox_h, termbox_a] do
      sh %((cd #{scintilla_termbox_dir} && make -j4 CXX=#{build.cxx.command} AR=#{build.archiver.command} #{debug_option} EXTRA_FLAGS="#{flags}"))
    end

    task :mruby_scintilla_termbox_compile_option do
      linker.flags_before_libraries << scintilla_a
      linker.flags_before_libraries << termbox_a

      linker.libraries << 'stdc++'
      linker.libraries << 'pthread'
      [cc, cxx, objc, mruby.cc, mruby.cxx, mruby.objc].each do |compiler|
        compiler.include_paths << "#{scintilla_dir}/include"
        compiler.include_paths << "#{scintilla_dir}/src"
        compiler.include_paths << scintilla_termbox_dir
        compiler.include_paths << "#{termbox_dir}/src"
      end
    end
    file "#{dir}/src/scintilla_termbox.c" => [:mruby_scintilla_termbox_compile_option, scintilla_a]
  end

  spec.download_scintilla
end
