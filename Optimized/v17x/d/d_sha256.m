function h = d_sha256(path)
    fid = fopen(path, 'r'); b = fread(fid, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('SHA-256'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end
