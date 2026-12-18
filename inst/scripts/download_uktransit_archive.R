#!/usr/bin/env Rscript
# Resumable archival downloader for uktransit (Phases B, C, D)
# Usage:
#   Rscript inst/scripts/download_uktransit_archive.R --phases=B,C,D --soft-cap-gb=450

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(prefix, default) {
  hit <- args[startsWith(args, prefix)]
  if (length(hit) == 0L) return(default)
  sub(prefix, "", hit[1L], fixed = TRUE)
}

phases <- trimws(unlist(strsplit(get_arg("--phases=", "B,C,D"), ",")))
soft_cap_gb <- as.numeric(get_arg("--soft-cap-gb=", "450"))

if (requireNamespace("pkgload", quietly = TRUE) && file.exists("DESCRIPTION")) {
  pkgload::load_all(".", quiet = TRUE)
} else {
  library(uktransit)
}

base_dir <- uk_get_data_directory()
message("=== uktransit Archive Downloader ===")
message("Target directory: ", base_dir, " (real: ", fs::path_real(base_dir), ")")
message("Phases: ", paste(phases, collapse = ", "), " | Soft cap: ", soft_cap_gb, " GiB")
message("Current disk usage: ", uk_disk_usage_gb(base_dir), " GiB")

run_safe <- function(source, dataset, url_hint, expr) {
  tryCatch({
    res <- expr
    paths <- unlist(res)
    if (length(paths) > 0L) {
      for (p in paths) {
        if (!is.na(p) && nzchar(p) && fs::file_exists(p)) {
          uk_manifest_log(source, dataset, url = url_hint, path = p, status = "ok")
        }
      }
    }
    invisible(paths)
  }, error = function(e) {
    msg <- conditionMessage(e)
    message("[WARN] ", source, "/", dataset, ": ", msg)
    uk_manifest_log(source, dataset, url = url_hint, path = NA_character_, status = "error", note = msg)
    invisible(character())
  })
}

# ==============================================================================
# PHASE B: Official Longitudinal Statistics, Devolved Nations, TfL, Reference
# ==============================================================================
if ("B" %in% phases) {
  message("\n--- PHASE B1: DfT Official Statistics (GOV.UK Content API) ---")
  dft_keys <- setdiff(names(uk_dft_slugs()), "bus_faster")
  for (k in dft_keys) {
    run_safe("govuk", k, unname(uk_dft_slugs()[k]), uk_govuk_download(k, throttle_sec = 0.2))
  }
  run_safe(
    "govuk", "bus_faster",
    unname(uk_dft_slugs()["bus_faster"]),
    uk_govuk_download("bus_faster", pattern = "bus", throttle_sec = 0.2)
  )

  message("\n--- PHASE B2: ORR Rail Data Portal (Static Tables + OpenAPI) ---")
  run_safe("orr_static", "all_tables", "https://dataportal.orr.gov.uk/about-this-site/sitemap", {
    uk_orr_download_table("all", throttle_sec = 0.3)
  })
  api_tbls <- tryCatch(uk_orr_api_list(), error = function(e) NULL)
  if (!is.null(api_tbls) && nrow(api_tbls) > 0L) {
    for (i in seq_len(nrow(api_tbls))) {
      th <- api_tbls$theme[i]
      tb <- api_tbls$table[i]
      run_safe("orr_api", paste0(th, "/", tb), "https://api.dataportal.orr.gov.uk/api/data/query", {
        Sys.sleep(0.4)
        uk_orr_api_download(th, tb, format = "csv")
      })
    }
  }

  message("\n--- PHASE B3: Devolved Nations (Scotland, Wales, NI) ---")
  run_safe("scotland", "sts_2025", "https://www.transport.gov.scot/publication/scottish-transport-statistics-2025/", {
    uk_scotland_sts_download(2025, throttle_sec = 0.2)
  })
  run_safe("scotland", "ttis_2024", "https://www.transport.gov.scot/publication/transport-and-travel-in-scotland-2024/", {
    resp <- httr2::request("https://www.transport.gov.scot/publication/transport-and-travel-in-scotland-2024/") |>
      httr2::req_user_agent(uk_user_agent()) |>
      httr2::req_perform()
    doc <- xml2::read_html(httr2::resp_body_string(resp))
    hrefs <- xml2::xml_attr(xml2::xml_find_all(doc, "//a[@href]"), "href")
    hrefs <- unique(hrefs[grepl("\\.(xlsx?|ods)(\\?.*)?$", hrefs, ignore.case = TRUE)])
    urls <- ifelse(grepl("^https?://", hrefs), hrefs, paste0("https://www.transport.gov.scot", hrefs))
    urls <- sub("\\?.*$", "", urls)
    d_out <- uk_get_data_directory("scotland/ttis_2024")
    vapply(urls, function(u) {
      uk_download_file(u, fs::path(d_out, basename(u)), throttle_sec = 0.2)
    }, character(1))
  })

  statswales_ids <- c(
    "2e94cd73-7ed8-453c-b59c-f8a8be235f3a",
    "9dfb7c8a-538f-4c72-b3bd-b0834213112e",
    "c17c0fd1-291e-4381-a10f-bafc1efe8983",
    "69ef40ea-d074-4c7f-a776-01c07c8e8fc2",
    "f30df51e-67f1-4077-8588-883fd89467fa",
    "bbd3992c-e5fe-49ef-bb8e-9dfe47586ead",
    "eb12752e-3adf-4fad-a1f2-2c8908978fa2",
    "d66a8618-389c-4bed-98df-583a4028581e",
    "81346d4c-3fb7-4cc1-ab17-f20be07c9b89",
    "0859ea7d-aa65-4e5e-8e76-506318ab3924",
    "475612f0-9e2f-4966-9fcd-b790b5a81b1f"
  )
  for (sw_id in statswales_ids) {
    run_safe("statswales", sw_id, sprintf("https://api.stats.gov.wales/v1/%s/download/csv", sw_id), {
      uk_statswales_download(sw_id, format = "csv")
    })
  }

  dmw_layers <- c(
    traveline_cymru_bus_routes = "https://datamap.gov.wales/geoserver/geonode/ows?service=WFS&version=1.0.0&request=GetFeature&typeName=geonode:Traveline_Cymru_BusRoutes&outputFormat=application/json",
    wales_bus_stations = "https://datamap.gov.wales/geoserver/geonode/ows?service=WFS&version=1.0.0&request=GetFeature&typeName=geonode:bus_stations&outputFormat=application/json"
  )
  for (nm in names(dmw_layers)) {
    run_safe("datamapwales", nm, unname(dmw_layers[nm]), {
      uk_download_file(unname(dmw_layers[nm]), uk_get_data_directory(fs::path("wales/datamapwales", paste0(nm, ".geojson"))))
    })
  }

  nisra_matrices <- c(
    "JOURMONTH", "BUSFUEL", "VEHICLEACCESSIBILITY", "INDATPUBEQ",
    "PUBTRANSEQ", "JMWCPTLGD", "NIMDM17T5",
    "CEPHNI52", "CEPHNI53", "CEPHNI54", "CEPHNI55"
  )
  for (m in nisra_matrices) {
    run_safe("nisra", m, paste0("nisra:", m), uk_nisra_download(m))
  }

  dfi_ni_urls <- c(
    "https://www.infrastructure-ni.gov.uk/system/files/2026-09/public_transport_statistics_northern_ireland_2025-26_tables_and_figures_1.ods",
    "https://www.infrastructure-ni.gov.uk/system/files/publications/infrastructure/ni-transport-statistics-2019-2020-tables-and-figures.ods"
  )
  for (u in dfi_ni_urls) {
    run_safe("dfi_ni", basename(u), u, {
      uk_download_file(u, uk_get_data_directory(fs::path("ni/dfi", basename(u))))
    })
  }

  opendatani_pkgs <- c(
    "translink-bus-stop-list",
    "translink-ulsterbus-routes",
    "translink-metro-bus-routes",
    "translink-ni-railways-stations",
    "northern-ireland-railways-stations",
    "northern-ireland-railways-halts",
    "northern-ireland-railways-platforms",
    "northern-ireland-railways-nir-railway-network"
  )
  for (pkg in opendatani_pkgs) {
    run_safe("opendatani", pkg, paste0("opendatani:", pkg), uk_ni_download_package(pkg))
  }
  run_safe("opendatani_timetables", "translink", "opendatani:translink", uk_ni_download_timetables())

  message("\n--- PHASE B4: TfL, London Datastore & TfL GIS ---")
  lds_ids <- c("ep8ow", "em8qy", "e5mwg", "24rz6", "e791n", "204ok", "2nw8y", "epr8d", "2r84d", "2r88d", "23gg1", "2g1xw")
  for (lid in lds_ids) {
    run_safe("london_datastore", lid, paste0("https://data.london.gov.uk/dataset/", lid), {
      uk_london_datastore_download(lid, throttle_sec = 0.2)
    })
  }

  for (pfx in c("NUMBAT/", "Network Demand/", "Annual Station Counts/", "RODS/", "Crowding/", "BUSTO/")) {
    run_safe("tfl_s3_crowding", pfx, "https://crowding.data.tfl.gov.uk/", {
      uk_tfl_s3_download("crowding", prefix = pfx, throttle_sec = 0.1)
    })
  }
  run_safe("tfl_syndication", "all", "https://tfl.gov.uk/tfl/syndication/feeds/", {
    uk_tfl_syndication_download()
  })
  run_safe("tfl_s3_timetables", "all", "https://timetables.data.tfl.gov.uk/", {
    uk_tfl_s3_download("timetables", throttle_sec = 0.1)
  })
  run_safe("tfl_s3_cycling", "ActiveTravelCountsProgramme", "https://cycling.data.tfl.gov.uk/", {
    uk_tfl_s3_download("cycling", prefix = "ActiveTravelCountsProgramme/", throttle_sec = 0.1)
  })

  # TfL GIS Hub DCAT catalog + PTAL 2023 CSV layers
  run_safe("tfl_gis", "data.json_and_ptal2023", "https://gis-tfl.opendata.arcgis.com/data.json", {
    d_gis <- uk_get_data_directory("tfl/gis")
    cat_path <- uk_download_file("https://gis-tfl.opendata.arcgis.com/data.json", fs::path(d_gis, "data.json"))
    dcat <- jsonlite::read_json(cat_path)
    out <- c(cat_path)
    for (ds in dcat$dataset) {
      ttl <- ds$title %||% ""
      if (grepl("PTAL.*2023|Bus.*Routes|Bus.*Stops|TfL.*Stations", ttl, ignore.case = TRUE)) {
        dists <- ds$distribution %||% list()
        for (dist in dists) {
          fmt <- tolower(dist$format %||% "")
          du <- dist$downloadURL %||% dist$accessURL %||% ""
          if (nzchar(du) && fmt %in% c("csv", "geojson") && !grepl("100m", ttl, ignore.case = TRUE)) {
            slug_f <- gsub("[^A-Za-z0-9_.-]+", "_", ttl)
            ext <- ifelse(fmt == "geojson", "geojson", "csv")
            dest_p <- fs::path(d_gis, sprintf("%s.%s", slug_f, ext))
            p_dl <- tryCatch(uk_download_file(du, dest_p, throttle_sec = 0.2), error = function(e) NULL)
            if (!is.null(p_dl)) out <- c(out, p_dl)
            break
          }
        }
      }
    }
    out
  })

  message("\n--- PHASE B5: Current National Reference, BODS, Rail/Coach GTFS, TfGM & TfWM ---")
  run_safe("naptan", "all_csv", "https://naptan.api.dft.gov.uk/v1/access-nodes?dataFormat=csv", uk_naptan_download(format = "csv"))
  run_safe("naptan", "all_xml", "https://naptan.api.dft.gov.uk/v1/access-nodes?dataFormat=xml", uk_naptan_download(format = "xml"))
  run_safe("nptg", "xml", "https://naptan.api.dft.gov.uk/v1/nptg", uk_nptg_download("xml"))
  run_safe("nptg", "csv", "https://naptan.api.dft.gov.uk/v1/nptg/localities", uk_nptg_download("csv"))
  run_safe("noc", "xml", "https://www.travelinedata.org.uk/noc/api/1.0/nocrecords.xml", uk_noc_download())

  for (bf in c("gtfs", "timetables_txc", "fares", "disruptions", "avl_sirivm", "avl_gtfsrt", "coach_txc", "coach_atco_cif", "data_catalogue")) {
    run_safe("bods_bulk", bf, paste0("bods:", bf), uk_bods_download_bulk(bf))
  }
  for (reg in setdiff(uk_bods_gtfs_regions(), "all")) {
    run_safe("bods_gtfs_regional", reg, paste0("bods_gtfs:", reg), uk_bods_download_gtfs(reg))
  }

  # TravelWhiz GB rail, coach & regional GTFS
  tw_feeds <- c(
    "gb-nationalrail.gtfs.zip", "uk-coach.gtfs.zip",
    paste0("uk-busmetro-", c("EA", "EM", "NE", "NW", "S", "SE-LONDON", "SW", "W", "WM", "Y"), ".gtfs.zip")
  )
  for (tf in tw_feeds) {
    u <- paste0("https://storage.travelwhiz.app/generated-gtfs/", tf)
    run_safe("travelwhiz", tf, u, {
      uk_download_file(u, uk_get_data_directory(fs::path("gtfs/travelwhiz", tf)), check_zip = TRUE, throttle_sec = 0.3)
    })
  }

  # Planar Network Rail GTFS & FlixBus GB GTFS
  run_safe("planar", "gb_rail_gtfs", "https://planarnetwork.github.io/gb-transit/gtfs.zip", {
    uk_download_file("https://planarnetwork.github.io/gb-transit/gtfs.zip", uk_get_data_directory("gtfs/planar/gb_rail_gtfs.zip"), check_zip = TRUE)
  })
  run_safe("flixbus", "gb_gtfs", "http://gtfs.gis.flix.tech/gtfs_generic_gb.zip", {
    uk_download_file("http://gtfs.gis.flix.tech/gtfs_generic_gb.zip", uk_get_data_directory("gtfs/flixbus/gtfs_generic_gb.zip"), check_zip = TRUE)
  })

  # Network Rail GIS & Station Reference
  rail_gis <- list(
    "openraildata_network_model.gpkg" = "https://github.com/openraildata/network-rail-gis/releases/download/20230711-01/network-model.gpkg",
    "openraildata_organisational_boundaries.gpkg" = "https://github.com/openraildata/network-rail-gis/releases/download/20230711-01/organisational-boundaries.gpkg",
    "openraildata_esta.gpkg" = "https://github.com/openraildata/network-rail-gis/releases/download/20230711-01/esta.gpkg",
    "raileasy_corpus.json" = "https://raw.githubusercontent.com/raileasyuk/railway-gis-data/main/source/corpus.json",
    "raileasy_tiplocs.gpkg" = "https://raw.githubusercontent.com/raileasyuk/railway-gis-data/main/rail-map/tiplocs.gpkg",
    "raileasy_filtered_tiplocs.csv" = "https://raw.githubusercontent.com/raileasyuk/railway-gis-data/main/rail-map/filtered_tiplocs.csv",
    "raileasy_tracks.gpkg" = "https://raw.githubusercontent.com/raileasyuk/railway-gis-data/main/rail-map/CleanedSimplifiedTracks.gpkg",
    "davwheat_stations.csv" = "https://raw.githubusercontent.com/davwheat/uk-railway-stations/main/stations.csv",
    "davwheat_stations.json" = "https://raw.githubusercontent.com/davwheat/uk-railway-stations/main/stations.json"
  )
  for (nm in names(rail_gis)) {
    u <- rail_gis[[nm]]
    run_safe("rail_gis", nm, u, uk_download_file(u, uk_get_data_directory(fs::path("rail/gis", nm))))
  }

  # TfGM feeds + GMAL 2014-2026 archive
  run_safe("tfgm", "all_feeds", "https://odata.tfgm.com/opendata/downloads/", uk_tfgm_download())
  run_safe("tfgm", "gmal_archive", "https://data.gov.uk/api/action/package_show?id=gm-accessibility-levels", uk_tfgm_gmal_archive(throttle_sec = 0.4))

  # TfWM (West Midlands) credential-authenticated GTFS & GTFS-RT feeds
  if (nzchar(Sys.getenv("TFWM_APP_ID")) && nzchar(Sys.getenv("TFWM_APP_KEY"))) {
    run_safe("tfwm", "gtfs", "http://api.tfwm.org.uk/gtfs/tfwm_gtfs.zip", uk_tfwm_download("gtfs"))
    run_safe("tfwm", "trip_updates", "http://api.tfwm.org.uk/gtfs/trip_updates", uk_tfwm_download("trip_updates"))
  } else {
    message("[SKIP] tfwm: set TFWM_APP_ID and TFWM_APP_KEY in .Renviron to archive West Midlands feeds.")
  }
}

# ==============================================================================
# PHASE C: Historical Archives (1830-2025)
# ==============================================================================
if ("C" %in% phases) {
  message("\n--- PHASE C1: NPTDR 2004-2011 (UK Government Web Archive) ---")
  for (yr in 2004:2011) {
    run_safe("nptdr", as.character(yr), paste0("nptdr:", yr), uk_nptdr_download(yr, throttle_sec = 1))
  }

  message("\n--- PHASE C2: Historical Rail Chronology, ATOC 2019-20, PBCC 2004-26 ---")
  hist_files <- list(
    "bl_stopsgb_stations.tsv" = "https://bl.iro.bl.uk/bitstreams/f3e098c4-5079-4f69-b339-d2cf8857e7ae/download",
    "bl_stopsgb_README.md" = "https://bl.iro.bl.uk/bitstreams/7f3249b9-873c-40f8-89b2-eed1a56647a1/download",
    "uk2gtfs_atoc_ttis627_202005.zip" = "https://github.com/itsleeds/UK2GTFS/releases/download/0.003/atoc_ttis627.zip",
    "uk2gtfs_gtfs_rail_201910.zip" = "https://github.com/itsleeds/UK2GTFS/releases/download/0.001/gtfs_rail.zip",
    "pbcc_pt_frequency_2004_2026.zip" = "https://pbcc.blob.core.windows.net/pbcc-data/bulk/pt_frequency_20261019.zip",
    "pbcc_stop_frequency_2020.zip" = "https://github.com/creds2/CarbonCalculator/releases/download/1.0/PBCC_transit_stop_frequency_2020.zip",
    "glasgow_enlighten_2454.zip" = "https://researchdata.gla.ac.uk/2454/2/Data_2454.zip"
  )
  for (nm in names(hist_files)) {
    u <- hist_files[[nm]]
    is_zip <- grepl("\\.zip$", nm)
    run_safe("history", nm, u, {
      uk_download_file(u, uk_get_data_directory(fs::path("history", nm)), check_zip = is_zip, throttle_sec = 0.5)
    })
  }

  message("\n--- PHASE C3: Historical NaPTAN/NPTG/BODS via UKGWA & Wayback ---")
  ukgwa_targets <- list(
    naptan_xml_ashx = "http://naptan.app.dft.gov.uk/DataRequest/Naptan.ashx",
    nptg_xml_ashx = "http://naptan.app.dft.gov.uk/DataRequest/Nptg.ashx",
    naptan_v1_csv = "https://naptan.api.dft.gov.uk/v1/access-nodes?dataFormat=csv",
    bods_gtfs_all = "https://data.bus-data.dft.gov.uk/timetable/download/gtfs-file/all/"
  )
  for (tname in names(ukgwa_targets)) {
    target_u <- ukgwa_targets[[tname]]
    run_safe("ukgwa_history", tname, target_u, {
      mems <- uk_ukgwa_mementos(target_u)
      if (nrow(mems) == 0L) return(character())
      mems$year <- substr(mems$timestamp, 1L, 4L)
      mems <- mems[!duplicated(mems$year), , drop = FALSE]
      d_out <- uk_get_data_directory(fs::path("history/ukgwa", tname))
      out <- character()
      for (i in seq_len(nrow(mems))) {
        ext <- if (tname == "naptan_v1_csv") "csv" else "zip"
        dest_p <- fs::path(d_out, sprintf("%s_%s.%s", tname, mems$timestamp[i], ext))
        p_dl <- tryCatch(
          uk_download_file(mems$raw_url[i], dest_p, throttle_sec = 1, check_zip = identical(ext, "zip")),
          error = function(e) { message("[WARN] UKGWA ", mems$timestamp[i], ": ", conditionMessage(e)); NULL }
        )
        if (!is.null(p_dl)) out <- c(out, p_dl)
      }
      out
    })
  }

  # Polite Wayback CDX annual NaPTAN CSV snapshots (2022, 2024, 2025)
  run_safe("wayback_naptan", "2022_2024_2025", "https://web.archive.org/cdx/search/cdx", {
    Sys.sleep(3)
    cdx_url <- "https://web.archive.org/cdx/search/cdx?url=https://naptan.api.dft.gov.uk/v1/access-nodes?dataFormat=csv&output=json&filter=statuscode:200&collapse=timestamp:6"
    resp <- httr2::request(cdx_url) |>
      httr2::req_user_agent(uk_user_agent()) |>
      httr2::req_timeout(60) |>
      httr2::req_perform()
    rows <- httr2::resp_body_json(resp)
    if (length(rows) <= 1L) return(character())
    hdr <- unlist(rows[[1L]])
    df <- do.call(rbind, lapply(rows[-1L], function(r) as.data.frame(stats::setNames(as.list(unlist(r)), hdr), stringsAsFactors = FALSE)))
    df$len <- suppressWarnings(as.numeric(df$length))
    df$yr <- substr(df$timestamp, 1L, 4L)
    df <- df[!is.na(df$len) & df$len > 20000000 & df$yr %in% c("2022", "2024", "2025"), , drop = FALSE]
    df <- df[!duplicated(df$yr), , drop = FALSE]
    out <- character()
    for (i in seq_len(nrow(df))) {
      w_url <- sprintf("https://web.archive.org/web/%sid_/%s", df$timestamp[i], df$original[i])
      dest_p <- uk_get_data_directory(fs::path("history/wayback_naptan", sprintf("naptan_%s.csv", df$timestamp[i])))
      p_dl <- tryCatch(uk_download_file(w_url, dest_p, throttle_sec = 3), error = function(e) NULL)
      if (!is.null(p_dl)) out <- c(out, p_dl)
    }
    out
  })

  message("\n--- PHASE C4: Curated Academic Research Archives (Zenodo) ---")
  zenodo_ids <- c(
    "4989413",  # Gallotti & Barthelemy Oct 2010 GB Multilayer Network (320 MB)
    "5520883",  # Living with Machines Historical British Railway Data (191 MB)
    "23727114", # Beeching Closures & Open/Closed Stations 1955-2021 (~3 MB)
    "24136259", # Historical GB Rail Accessibility 1750-Today (~1 MB)
    "24134386", # Bus Deserts in England 2026 (18.7 MB)
    "18313509", # London Underground Stations Metadata
    "14778265", # UBDC GB Accessibility Indicators 2023 (143 MB)
    "14778674", # UBDC GB Public Transport Travel Time Matrices 2023 (1.16 GB)
    "15459184", # 2024 England BODS GTFS Snapshots (1.92 GB)
    "19889312", # Exeter rt2gtfs Sep 2025 Scheduled + Observed GTFS (7.74 GB)
    "14779119"  # UBDC Historical BODS GTFS Archive 2021-Jun 2023 (18.21 GB)
  )
  for (zid in zenodo_ids) {
    if (uk_disk_usage_gb(base_dir) >= soft_cap_gb) {
      message("[CAP] Reached soft cap ", soft_cap_gb, " GiB; stopping Zenodo downloads.")
      break
    }
    run_safe("zenodo", zid, paste0("https://zenodo.org/records/", zid), uk_zenodo_download(zid, throttle_sec = 0.5))
  }
}

# ==============================================================================
# PHASE D: Bulk Historical BODS Timetables & GTFS-RT (data.datalibrary.uk)
# ==============================================================================
if ("D" %in% phases) {
  message("\n--- PHASE D: Open Innovations BODS Archive (Jun 2025 - Dec 2026) ---")
  all_dates <- seq(as.Date("2025-06-18"), as.Date("2026-12-01"), by = "day")
  # Weekly Wednesdays for timetables
  wed_dates <- all_dates[format(all_dates, "%u") == "3"]
  for (d in as.list(wed_dates)) {
    if (uk_disk_usage_gb(base_dir) >= soft_cap_gb) {
      message("[CAP] Reached soft cap ", soft_cap_gb, " GiB during Phase D timetables; stopping.")
      break
    }
    target_f <- uk_get_data_directory(fs::path("datalibrary_bods/timetables", sprintf("timetables-%s.zip", format(d, "%Y%m%d"))))
    already <- fs::file_exists(target_f) && as.numeric(fs::file_size(target_f)) > 0
    run_safe("datalibrary_timetables", as.character(d), "https://data.datalibrary.uk/transport/BODS-ARCHIVE/", {
      uk_datalibrary_bods_download("timetables", dates = d, throttle_sec = 3.5)
    })
    if (!already) Sys.sleep(3.5)
  }

  # Bi-weekly (1st & 3rd Wednesday of each month) for GTFS-RT
  ym <- format(wed_dates, "%Y-%m")
  biweekly_idx <- unlist(tapply(seq_along(wed_dates), ym, function(idx) idx[c(1L, 3L)[c(1L, 3L) <= length(idx)]]))
  rt_dates <- wed_dates[sort(unique(biweekly_idx))]
  for (d in as.list(rt_dates)) {
    if (uk_disk_usage_gb(base_dir) >= soft_cap_gb) {
      message("[CAP] Reached soft cap ", soft_cap_gb, " GiB during Phase D gtfsrt; stopping.")
      break
    }
    target_f <- uk_get_data_directory(fs::path("datalibrary_bods/gtfsrt", sprintf("gtfsrt-%s.zip", format(d, "%Y%m%d"))))
    already <- fs::file_exists(target_f) && as.numeric(fs::file_size(target_f)) > 0
    run_safe("datalibrary_gtfsrt", as.character(d), "https://data.datalibrary.uk/transport/BODS-ARCHIVE/", {
      uk_datalibrary_bods_download("gtfsrt", dates = d, throttle_sec = 3.5)
    })
    if (!already) Sys.sleep(3.5)
  }
}

message("\n=== Complete! Final disk usage: ", uk_disk_usage_gb(base_dir), " GiB ===")
