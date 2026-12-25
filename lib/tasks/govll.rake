namespace :govll do
  desc "Configure CONSUL as petitions.govll.org: citizen proposals (petitions) only"
  task configure: :environment do
    settings = {
      # Only citizen proposals stay on; they are shown to the public as petitions.
      "process.debates" => false,
      "process.proposals" => true,
      "process.polls" => false,
      "process.budgets" => false,
      "process.legislation" => false,

      # Features that belong to the switched-off processes, or that we don't want.
      "feature.sdg" => false,
      "feature.community" => false,
      "feature.signature_sheets" => false,
      "feature.user.recommendations" => false,
      "feature.user.recommendations_on_debates" => false,
      "feature.user.recommendations_on_proposals" => false,
      "feature.featured_proposals" => false,
      "feature.map" => false,
      "feature.graphql_api" => false,
      "feature.machine_learning" => false,
      "feature.remote_translations" => false,
      "feature.help_page" => false,
      "feature.allow_images" => false,
      "feature.allow_attached_documents" => false,
      "feature.cookies_consent" => false,

      # No third-party sign-in: accounts are plain email + password on our host.
      "feature.facebook_login" => false,
      "feature.google_login" => false,
      "feature.twitter_login" => false,
      "feature.wordpress_login" => false,
      "feature.oidc_login" => false,
      "feature.saml_login" => false,

      # No census in Links Land: any confirmed account can sign.
      "feature.user.skip_verification" => "true",

      "homepage.widgets.feeds.debates" => false,
      "homepage.widgets.feeds.processes" => false,
      "homepage.widgets.feeds.proposals" => true,

      # Carried over from the old e-petitions site (threshold for debate 4, 3 months).
      "votes_for_proposal_success" => 4,
      "months_to_archive_proposals" => 3,
      "min_age_to_participate" => 13,

      # English only: the petition wording exists in English alone.
      "locales.enabled" => "en",
      "locales.default" => "en",

      "org_name" => "Links Land Petitions",
      "proposal_code_prefix" => "LLP",
      "mailer_from_name" => "Links Land Petitions",
      "mailer_from_address" => "citizens@govll.org",
      "meta_title" => "Petitions - Constitutional Monarchy of Links Land",
      "meta_description" => "Start or sign a petition to the Government and Chamber of Commons of Links Land."
    }

    settings.each { |key, value| Setting[key] = value }
    puts "Applied #{settings.size} GovLL petitions settings."
  end

  desc "Load the privacy notice and terms from db/govll_pages into the CMS pages"
  task pages: :environment do
    pages = {
      "privacy" => { title: "Privacy notice",
                     subtitle: "How we handle your information when you use the petitions service." },
      "conditions" => { title: "Terms and conditions",
                        subtitle: "The rules for starting, signing and commenting on petitions." }
    }

    pages.each do |slug, text|
      page = SiteCustomization::Page.find_or_initialize_by(slug: slug)
      page.status = "published"
      page.print_content_flag = true
      I18n.with_locale(:en) do
        page.title = text[:title]
        page.subtitle = text[:subtitle]
        page.content = File.read(Rails.root.join("db/govll_pages/#{slug}.html"))
      end
      page.save!
      puts "Loaded /#{slug}"
    end
  end

  desc "Make the account with EMAIL an administrator (the person registers and confirms first)"
  task :make_admin, [:email] => :environment do |_task, args|
    user = User.find_by!(email: args[:email].to_s.strip.downcase)
    abort "#{user.username} has not confirmed their email yet." unless user.confirmed?
    user.create_administrator unless user.administrator?
    puts "#{user.username} is now an administrator."
  end

  desc "Remove CONSUL's seeded admin@consul.dev account (needs another administrator first)"
  task remove_default_admin: :environment do
    seeded = User.find_by(email: "admin@consul.dev")
    abort "No seeded admin account found: nothing to do." unless seeded
    others = Administrator.where.not(user_id: seeded.id)
    abort "Refusing: make a real administrator first (rake govll:make_admin[email])." if others.none?
    seeded.administrator&.destroy!
    seeded.erase("Seeded default account removed at deploy")
    puts "Removed the seeded admin account."
  end

  desc "Pause or reopen sign-up: rake govll:signup[closed] or rake govll:signup[open]"
  task :signup, [:state] => :environment do |_task, args|
    closed = args[:state].to_s == "closed"
    abort "Say closed or open." unless %w[closed open].include?(args[:state].to_s)
    Setting["govll.signup_closed"] = closed ? "true" : nil
    puts "Sign-up is now #{closed ? 'paused' : 'open'}."
  end

  desc "Create a confirmed administrator with a random password, shown once to whoever runs this"
  task :create_admin, [:email, :username] => :environment do |_task, args|
    email = args[:email].to_s.strip.downcase
    abort "Give an email address." if email.blank?
    abort "An account with that email already exists." if User.exists?(email: email)

    password = SecureRandom.alphanumeric(20)
    user = User.new(
      email: email,
      username: args[:username].presence || "Petitions admin",
      password: password,
      password_confirmation: password,
      terms_of_service: "1",
      confirmed_at: Time.current
    )
    user.save!
    user.create_administrator
    puts "Administrator created: #{user.username} (#{email})"
    puts "Password: #{password}"
    puts "Write it down now: it is not stored anywhere else and will not be shown again."
  end

  desc "Re-create the old site's 'National animal' petition, marked as a test, by the account with EMAIL"
  task :test_petition, [:email] => :environment do |_task, args|
    author = User.find_by!(email: args[:email].to_s.strip.downcase)
    title = "Test petition: National animal"
    if Proposal.find_by(title: title)
      puts "The test petition already exists: nothing to do."
      next
    end

    # Text carried over word for word from petition 5 on the old e-petitions site
    # (opened 9 August 2026). Its 2 signatures could not be carried over.
    petition = Proposal.new(
      author: author,
      title: title,
      summary: "This is a test petition, carried over from the old petitions site. " \
               "Give us a national animal.",
      description: "<p><strong>This is a test petition.</strong> It was first published on the old " \
                   "petitions site on 9 August 2026 and has been copied here to test the new service. " \
                   "Signatures from the old site could not be carried over.</p>" \
                   "<p>Every country has a national animal and i think we should too. " \
                   "Personally i suggest something like a capybara or a pigeon.</p>",
      tag_list: "Test",
      terms_of_service: "1",
      published_at: Time.current
    )
    petition.save!
    puts "Created test petition #{petition.id}: /proposals/#{petition.id}"
  end

  desc "Delete visit records older than 14 days (run daily from cron)"
  task purge_visits: :environment do
    count = Visit.where(started_at: ...14.days.ago).delete_all
    puts "Deleted #{count} visit records older than 14 days."
  end

  desc "Regenerate config/locales/custom/en/petitions.yml (proposal -> petition, support -> sign)"
  task petition_texts: :environment do
    require "yaml"

    files = %w[general activerecord mailers pages responders devise_views documents images milestones]
    words = [
      [/\bproposals\b/, "petitions"], [/\bProposals\b/, "Petitions"], [/\bPROPOSALS\b/, "PETITIONS"],
      [/\bproposal\b/, "petition"], [/\bProposal\b/, "Petition"], [/\bPROPOSAL\b/, "PETITION"],
      [/\bCity Council\b/, "Government"], [/\bcity council\b/, "Government"]
    ]
    support_words = [
      [/\bsupporters\b/, "signatories"], [/\bSupporters\b/, "Signatories"],
      [/\bsupports\b/, "signatures"], [/\bSupports\b/, "Signatures"], [/\bSUPPORTS\b/, "SIGNATURES"],
      [/\bsupported\b/, "signed"], [/\bSupported\b/, "Signed"],
      [/\bsupporting\b/, "signing"], [/\bSupporting\b/, "Signing"],
      [/\bsupport\b/, "sign"], [/\bSupport\b/, "Sign"]
    ]

    rewrite = lambda do |node, path|
      case node
      when Hash
        node.each_with_object({}) do |(key, value), out|
          changed = rewrite.call(value, path + [key.to_s])
          out[key] = changed unless changed.nil?
        end.presence
      when String
        # Leave %{interpolations} and HTML tags alone; rewrite only the prose between them.
        parts = node.split(/(%\{[^}]*\}|<[^>]*>)/)
        context = path.any? { |part| part.include?("proposal") }
        prose = parts.each_with_index.map { |part, i| i.odd? ? part : words.inject(part) { |t, (p, to)| t.gsub(p, to) } }
        context ||= prose.each_with_index.any? { |part, i| i.even? && part.match?(/petition/i) }
        if context
          prose = prose.each_with_index.map { |part, i| i.odd? ? part : support_words.inject(part) { |t, (p, to)| t.gsub(p, to) } }
        end
        text = prose.join
        text == node ? nil : text
      end
    end

    result = {}
    files.each do |name|
      source = YAML.load_file(Rails.root.join("config/locales/en/#{name}.yml"), aliases: true)
      changed = rewrite.call(source, [])
      result.deep_merge!(changed) if changed
    end

    # Keys written by hand in govll.yml always win: drop them from the generated file.
    manual = YAML.load_file(Rails.root.join("config/locales/custom/en/govll.yml"), aliases: true)
    prune = lambda do |generated, hand|
      hand.each do |key, value|
        next unless generated.key?(key)
        if value.is_a?(Hash) && generated[key].is_a?(Hash)
          prune.call(generated[key], value)
          generated.delete(key) if generated[key].empty?
        else
          generated.delete(key)
        end
      end
    end
    prune.call(result, manual)

    target = Rails.root.join("config/locales/custom/en/petitions.yml")
    FileUtils.mkdir_p(target.dirname)
    File.write(target, "# Generated by `rake govll:petition_texts`. Edit the task, not this file.\n" +
                       result.to_yaml(line_width: -1))
    puts "Wrote #{target}"
  end
end
